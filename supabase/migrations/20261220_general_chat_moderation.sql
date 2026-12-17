-- ============================================================
-- YKS ARENA — GENEL SOHBET YÖNETİMİ (katılımcı menüsü: uzaklaştır / sustur / yasakla)
-- Dosya: supabase/migrations/20261220_general_chat_moderation.sql
-- Ön koşul: 20261217_general_chat.sql, 20261218_general_chat_soft_delete.sql,
--           20261219_general_chat_presence.sql (canlıda uygulandı).
--
-- AMAÇ
--   * Katılımcı listesindeki üç nokta menüsünün sunucu tarafı:
--       - kick  : kullanıcıyı sohbet odasından çıkarır (presence satırı silinir, olaya kayıt düşer)
--       - mute  : belirlenen süre boyunca genel sohbette MESAJ GÖNDEREMEZ (okuyabilir)
--       - ban   : belirlenen süre boyunca genel sohbete ERİŞEMEZ (okuyamaz, yazamaz, çevrimiçi sayılmaz)
--       - revoke: aktif susturmayı / sohbet yasağını kaldırır
--   * Yeni tablo: public.general_chat_sanctions (kick + mute olayları; ban mevcut
--     profiles.chat_banned_until + user_bans(chat_only=true) altyapısını kullanır).
--   * Tüm işlemler admin_audit_log'a yazılır (audit_log); sebep ve süre kaydedilir.
--
-- YETKİ HİYERARŞİSİ (sunucuda zorunlu — arayüz atlatılsa bile geçerli)
--   * admin  : normal kullanıcılar ve moderatörler üzerinde yetkili; BAŞKA ADMİN'e dokunamaz.
--   * moderator: YALNIZ normal kullanıcılar üzerinde yetkili; admin ve moderatörlere dokunamaz.
--   * Kimse kendisine işlem uygulayamaz; rol yükseltme yolu yok (admin_set_role zaten only_admin).
--   * admin_set_ban da aynı hiyerarşiyle sertleştirilir (moderatör, admin/moderatör banlayamaz).
--
-- SÜRE
--   * p_minutes: 1..5256000 (5256000 ve üzeri = kalıcı/'infinity').
--   * Süre dolunca erişim/yazma OTOMATİK geri gelir (now() karşılaştırmaları; zamanlayıcı gerekmez).
--
-- GİZLİLİK
--   * general_chat_sanctions: RLS açık; SELECT yalnız kendi satırı veya staff. Yazma yalnız RPC.
--   * general_chat_my_state: herkes YALNIZ kendi durumunu görür (sebep + bitiş + son kick).
--   * general_chat_presence_list: yalnız staff (değişmedi) + satır başına susturma/yasak durumu eklenir.
--
-- MEVCUT VERİ: DROP TABLE / TRUNCATE / veri silme YOKTUR. Mevcut mesajlar, coin, envanter,
-- mağaza ve diğer sohbet türleri (dm/clan/room) DEĞİŞMEZ.
-- IDEMPOTENT: Tekrar çalıştırılabilir.
--
-- GERİ DÖNÜŞ: aşağıdaki yeni fonksiyonları/tabloyu düşürmek yeterlidir; 20261217/20261218/20261219
-- dosyalarındaki list/send/tick/presence_list tanımları tekrar çalıştırılarak eski hâle dönülür.
-- ============================================================

-- ============================================================
-- 0) ÖN KONTROL
-- ============================================================
do $$
declare
  v_missing text[] := array[]::text[];
begin
  if to_regclass('public.profiles') is null then v_missing := array_append(v_missing, 'profiles'); end if;
  if to_regclass('public.user_bans') is null then v_missing := array_append(v_missing, 'user_bans'); end if;
  if to_regclass('public.general_chat_messages') is null then v_missing := array_append(v_missing, 'general_chat_messages (once 20261217)'); end if;
  if not exists (
    select 1 from pg_attribute
     where attrelid = to_regclass('public.general_chat_messages') and attname = 'deleted_at' and not attisdropped
  ) then v_missing := array_append(v_missing, 'general_chat_messages.deleted_at (once 20261218)'); end if;
  if to_regclass('public.general_chat_presence') is null then v_missing := array_append(v_missing, 'general_chat_presence (once 20261219)'); end if;
  if to_regprocedure('public.is_staff_auth()') is null then v_missing := array_append(v_missing, 'is_staff_auth()'); end if;
  if to_regprocedure('public.audit_log(text,uuid,text)') is null then v_missing := array_append(v_missing, 'audit_log(text,uuid,text)'); end if;
  if cardinality(v_missing) > 0 then
    raise exception 'general_chat_moderation on kontrol: eksik nesne: %', array_to_string(v_missing, ', ');
  end if;
end $$;

-- ============================================================
-- 1) TABLO: general_chat_sanctions (kick + mute)
-- ============================================================
create table if not exists public.general_chat_sanctions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('kick', 'mute')),
  reason text,
  created_by uuid,
  created_at timestamptz not null default now(),
  until_at timestamptz not null,
  revoked_at timestamptz,
  revoked_by uuid
);

create index if not exists general_chat_sanctions_user_idx
  on public.general_chat_sanctions(user_id, kind, created_at desc);

alter table public.general_chat_sanctions enable row level security;

-- Kullanıcı YALNIZ kendi satırlarını görür (kick/mute bildirimi için); staff tümünü görür.
drop policy if exists general_chat_sanctions_read on public.general_chat_sanctions;
create policy general_chat_sanctions_read on public.general_chat_sanctions
  for select to authenticated using (user_id = auth.uid() or public.is_staff_auth());

revoke all on public.general_chat_sanctions from public;
revoke all on public.general_chat_sanctions from anon;
revoke all on public.general_chat_sanctions from authenticated;
grant select on public.general_chat_sanctions to authenticated; -- RLS: kendi satırı / staff

-- Realtime: kullanıcı kendi susturma/uzaklaştırma olayını anında alır.
do $$ begin
  alter publication supabase_realtime add table public.general_chat_sanctions;
exception when others then null; end $$;

-- ============================================================
-- 2) YARDIMCI: yetki hiyerarşisi kontrolü (yalnız iç kullanım — authenticated'a kapalı)
--    Döner: null = izinli; aksi hâlde hata kodu.
-- ============================================================
create or replace function public.general_chat_staff_check(p_target uuid)
returns text
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_actor uuid := auth.uid();
  v_actor_role text;
  v_target_role text;
begin
  if v_actor is null then return 'auth_required'; end if;
  select role into v_actor_role from public.profiles where id = v_actor;
  if v_actor_role is null or v_actor_role not in ('admin', 'moderator') then return 'staff_only'; end if;
  if p_target is null then return 'target_required'; end if;
  select role into v_target_role from public.profiles where id = p_target;
  if not found then return 'target_not_found'; end if;
  if p_target = v_actor then return 'self_not_allowed'; end if;
  if v_target_role not in ('admin', 'moderator') then v_target_role := 'user'; end if;
  -- moderatör: yalnız normal kullanıcı; admin: moderatör + normal kullanıcı (başka admin'e dokunamaz)
  if v_actor_role = 'moderator' and v_target_role <> 'user' then return 'not_allowed'; end if;
  if v_actor_role = 'admin' and v_target_role = 'admin' then return 'not_allowed'; end if;
  return null;
end $$;

revoke all on function public.general_chat_staff_check(uuid) from public;
revoke all on function public.general_chat_staff_check(uuid) from anon;
revoke all on function public.general_chat_staff_check(uuid) from authenticated;

-- ============================================================
-- 3) RPC: işlem uygula (kick / mute / ban)
-- ============================================================
create or replace function public.general_chat_moderate(p_target uuid, p_kind text, p_minutes int, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_err text;
  v_actor uuid := auth.uid();
  v_kind text := lower(btrim(coalesce(p_kind, '')));
  v_minutes int := p_minutes;
  v_reason text := nullif(btrim(left(coalesce(p_reason, ''), 200)), '');
  v_until timestamptz;
  v_at timestamptz := now();
begin
  v_err := public.general_chat_staff_check(p_target);
  if v_err is not null then raise exception '%', v_err; end if;
  if v_kind not in ('kick', 'mute', 'ban') then raise exception 'invalid_kind'; end if;
  if v_reason is null then v_reason := 'Sebep belirtilmedi'; end if;

  if v_kind = 'kick' then
    -- Odadan çıkar: çevrimiçi kaydı silinir; istemci kendi olayını realtime/RPC ile görüp sohbetten ayrılır.
    delete from public.general_chat_presence where user_id = p_target;
    insert into public.general_chat_sanctions(user_id, kind, reason, created_by, created_at, until_at)
    values (p_target, 'kick', v_reason, v_actor, v_at, v_at);
    perform public.audit_log('general_chat_kick', p_target, 'reason=' || v_reason);
    return jsonb_build_object('ok', true, 'kind', 'kick', 'at', v_at);
  end if;

  if v_minutes is null or v_minutes < 1 or v_minutes > 5256000 then raise exception 'invalid_minutes'; end if;
  v_until := case when v_minutes >= 5256000 then 'infinity'::timestamptz else v_at + make_interval(mins => v_minutes) end;

  if v_kind = 'mute' then
    -- Önceki aktif susturmayı kapat (geçmiş kayıt korunur), yenisini ekle.
    update public.general_chat_sanctions
       set revoked_at = v_at, revoked_by = v_actor
     where user_id = p_target and kind = 'mute' and revoked_at is null and until_at > v_at;
    insert into public.general_chat_sanctions(user_id, kind, reason, created_by, created_at, until_at)
    values (p_target, 'mute', v_reason, v_actor, v_at, v_until);
    perform public.audit_log('general_chat_mute', p_target,
      'minutes=' || v_minutes || ' until=' || v_until::text || ' reason=' || v_reason);
    return jsonb_build_object('ok', true, 'kind', 'mute', 'until_at', v_until, 'minutes', v_minutes, 'reason', v_reason);
  end if;

  -- ban: mevcut sohbet yasağı altyapısı (profiles.chat_banned_until + user_bans.chat_only)
  update public.profiles set chat_banned_until = v_until where id = p_target;
  update public.user_bans set unbanned_at = v_at, unbanned_by = v_actor
   where user_id = p_target and chat_only = true and unbanned_at is null;
  insert into public.user_bans(user_id, banned_by, chat_only, reason, until_at)
  values (p_target, v_actor, true, 'Genel sohbet: ' || v_reason, v_until);
  -- Yasaklanan kişi odada kalmasın: çevrimiçi kaydı silinir, istemcisi kilit ekranına geçer.
  delete from public.general_chat_presence where user_id = p_target;
  perform public.audit_log('general_chat_ban', p_target,
    'minutes=' || v_minutes || ' until=' || v_until::text || ' reason=' || v_reason);
  return jsonb_build_object('ok', true, 'kind', 'ban', 'until_at', v_until, 'minutes', v_minutes, 'reason', v_reason);
end $$;

revoke all on function public.general_chat_moderate(uuid, text, int, text) from public;
revoke all on function public.general_chat_moderate(uuid, text, int, text) from anon;
grant execute on function public.general_chat_moderate(uuid, text, int, text) to authenticated;

-- ============================================================
-- 4) RPC: işlemi geri al (mute / ban)
-- ============================================================
create or replace function public.general_chat_moderation_revoke(p_target uuid, p_kind text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_err text;
  v_actor uuid := auth.uid();
  v_kind text := lower(btrim(coalesce(p_kind, '')));
  v_reason text := nullif(btrim(left(coalesce(p_reason, ''), 200)), '');
  v_n int := 0;
  v_at timestamptz := now();
begin
  v_err := public.general_chat_staff_check(p_target);
  if v_err is not null then raise exception '%', v_err; end if;
  if v_kind not in ('mute', 'ban') then raise exception 'invalid_kind'; end if;
  if v_reason is null then v_reason := 'Sebep belirtilmedi'; end if;

  if v_kind = 'mute' then
    update public.general_chat_sanctions
       set revoked_at = v_at, revoked_by = v_actor
     where user_id = p_target and kind = 'mute' and revoked_at is null and until_at > v_at;
    get diagnostics v_n = row_count;
    perform public.audit_log('general_chat_unmute', p_target, 'reason=' || v_reason);
    return jsonb_build_object('ok', true, 'kind', 'mute', 'revoked', v_n);
  end if;

  -- ban kaldırma: chat_banned_until temizlenir, açık user_bans(chat_only) satırı kapatılır.
  update public.profiles set chat_banned_until = null where id = p_target;
  update public.user_bans set unbanned_at = v_at, unbanned_by = v_actor
   where user_id = p_target and chat_only = true and unbanned_at is null;
  get diagnostics v_n = row_count;
  perform public.audit_log('general_chat_unban', p_target, 'reason=' || v_reason);
  return jsonb_build_object('ok', true, 'kind', 'ban', 'revoked', v_n);
end $$;

revoke all on function public.general_chat_moderation_revoke(uuid, text, text) from public;
revoke all on function public.general_chat_moderation_revoke(uuid, text, text) from anon;
grant execute on function public.general_chat_moderation_revoke(uuid, text, text) to authenticated;

-- ============================================================
-- 5) RPC: kendi durumum (sebep + bitiş + son uzaklaştırma) — herkes yalnız kendini görür
-- ============================================================
create or replace function public.general_chat_my_state()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_chat_until timestamptz;
  v_acc_until timestamptz;
  v_ban_until timestamptz;
  v_ban_reason text;
  v_mute_until timestamptz;
  v_mute_reason text;
  v_kick_at timestamptz;
  v_kick_reason text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select p.chat_banned_until, p.banned_until into v_chat_until, v_acc_until
    from public.profiles p where p.id = v_uid;

  v_ban_until := greatest(coalesce(v_chat_until, 'epoch'::timestamptz), coalesce(v_acc_until, 'epoch'::timestamptz));
  if v_ban_until <= now() then v_ban_until := null; end if;
  if v_ban_until is not null then
    if v_chat_until is not null and v_chat_until > now() then
      select ub.reason into v_ban_reason from public.user_bans ub
       where ub.user_id = v_uid and ub.chat_only = true and ub.unbanned_at is null
       order by ub.created_at desc limit 1;
    else
      select ub.reason into v_ban_reason from public.user_bans ub
       where ub.user_id = v_uid and ub.chat_only = false and ub.unbanned_at is null
       order by ub.created_at desc limit 1;
    end if;
  end if;

  select ms.until_at, ms.reason into v_mute_until, v_mute_reason
    from public.general_chat_sanctions ms
   where ms.user_id = v_uid and ms.kind = 'mute' and ms.revoked_at is null and ms.until_at > now()
   order by ms.created_at desc limit 1;

  select ks.created_at, ks.reason into v_kick_at, v_kick_reason
    from public.general_chat_sanctions ks
   where ks.user_id = v_uid and ks.kind = 'kick'
   order by ks.created_at desc limit 1;

  return jsonb_build_object(
    'banned_until', v_ban_until,
    'ban_reason', coalesce(v_ban_reason, ''),
    'muted_until', v_mute_until,
    'mute_reason', coalesce(v_mute_reason, ''),
    'kicked_at', v_kick_at,
    'kick_reason', coalesce(v_kick_reason, ''),
    'server_now', now()
  );
end $$;

revoke all on function public.general_chat_my_state() from public;
revoke all on function public.general_chat_my_state() from anon;
grant execute on function public.general_chat_my_state() to authenticated;

-- ============================================================
-- 6) general_chat_list: aktif sohbet/hesap yasağında erişim reddi ('chat_banned')
--    (20261218 sürümü + yasak kontrolü; silinme alanları aynen korunur)
-- ============================================================
create or replace function public.general_chat_list(p_limit int default 100)
returns jsonb
language plpgsql
security definer
stable
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_limit int := greatest(1, least(coalesce(p_limit, 100), 200));
  v jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if exists (
    select 1 from public.profiles p
     where p.id = v_uid
       and ((p.chat_banned_until is not null and p.chat_banned_until > now())
         or (p.banned_until is not null and p.banned_until > now()))
  ) then
    raise exception 'chat_banned';
  end if;
  select coalesce(jsonb_agg(x order by x.created_at asc), '[]'::jsonb) into v
    from (
      select m.id, m.sender_id,
             case when m.deleted_at is null then m.content else '' end as content,
             m.created_at,
             m.deleted_at, m.deleted_by, m.deleted_by_role,
             case when m.deleted_at is null then null
                  else coalesce(dp.display_name, dp.username, '') end as deleted_by_name,
             coalesce(p.display_name, p.username, 'Oyuncu') as display_name,
             p.username, p.avatar_url, p.role, p.equipped_cosmetics
        from public.general_chat_messages m
        left join public.profiles p on p.id = m.sender_id
        left join public.profiles dp on dp.id = m.deleted_by
       order by m.created_at desc
       limit v_limit
    ) x;
  return coalesce(v, '[]'::jsonb);
end $$;

revoke all on function public.general_chat_list(int) from public;
revoke all on function public.general_chat_list(int) from anon;
grant execute on function public.general_chat_list(int) to authenticated;

-- ============================================================
-- 7) general_chat_send: susturma kontrolü ('chat_muted:<bitiş>') + mevcut moderasyon
--    (20261217 sürümü + susturma; enforce_chat yasağı zaten uygular)
-- ============================================================
create or replace function public.general_chat_send(p_content text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_txt text := btrim(coalesce(p_content, ''));
  v_recent int;
  v_id uuid;
  v_at timestamptz;
  v_mute_until timestamptz;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if char_length(v_txt) < 1 or char_length(v_txt) > 500 then raise exception 'invalid_content'; end if;

  -- Susturma (genel sohbet): süre boyunca mesaj gönderilemez; süre dolunca kendiliğinden kalkar.
  select s.until_at into v_mute_until
    from public.general_chat_sanctions s
   where s.user_id = v_uid and s.kind = 'mute' and s.revoked_at is null and s.until_at > now()
   order by s.created_at desc limit 1;
  if v_mute_until is not null then
    raise exception 'chat_muted:%', case when v_mute_until = 'infinity'::timestamptz then 'infinity'
      else to_char(v_mute_until at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') end;
  end if;

  -- Hız sınırı: aynı kullanıcı en az 2 sn arayla ve dakikada en fazla 12 mesaj.
  if exists (
    select 1 from public.general_chat_messages
     where sender_id = v_uid and created_at > now() - interval '2 seconds'
  ) then
    raise exception 'rate_limited:slow_down';
  end if;
  select count(*) into v_recent
    from public.general_chat_messages
   where sender_id = v_uid and created_at > now() - interval '60 seconds';
  if v_recent >= 12 then raise exception 'rate_limited:too_many'; end if;

  -- Mevcut moderasyon: hesap banı, chat_freeze (global + general), sohbet yasağı,
  -- kelime filtresi ve kademeli cezalar. İhlalde exception fırlatır, mesaj kaydedilmez.
  perform public.enforce_chat('general', v_txt);

  insert into public.general_chat_messages(sender_id, content)
  values (v_uid, v_txt)
  returning id, created_at into v_id, v_at;

  return jsonb_build_object('id', v_id, 'sender_id', v_uid, 'content', v_txt, 'created_at', v_at);
end $$;

revoke all on function public.general_chat_send(text) from public;
revoke all on function public.general_chat_send(text) from anon;
grant execute on function public.general_chat_send(text) to authenticated;

-- ============================================================
-- 8) general_chat_presence_tick: yasaklı/hesabı banlı kullanıcı çevrimiçi sayılmaz
--    (eşik 70 sn; 20261219 sürümü + yasak kontrolü)
-- ============================================================
create or replace function public.general_chat_presence_tick()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_count integer;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if not exists (select 1 from public.profiles where id = v_uid) then
    raise exception 'auth_required';
  end if;
  if exists (
    select 1 from public.profiles p
     where p.id = v_uid
       and ((p.chat_banned_until is not null and p.chat_banned_until > now())
         or (p.banned_until is not null and p.banned_until > now()))
  ) then
    delete from public.general_chat_presence where user_id = v_uid;
    raise exception 'chat_banned';
  end if;

  insert into public.general_chat_presence(user_id, last_seen)
  values (v_uid, now())
  on conflict (user_id) do update set last_seen = excluded.last_seen;

  -- 1 günden eski artık kayıtları temizle (kullanıcı başına tek satır olduğu için sınırlı).
  delete from public.general_chat_presence
   where last_seen < now() - interval '1 day';

  select count(*) into v_count
    from public.general_chat_presence
   where last_seen > now() - interval '70 seconds';
  return coalesce(v_count, 0);
end $$;

revoke all on function public.general_chat_presence_tick() from public;
revoke all on function public.general_chat_presence_tick() from anon;
grant execute on function public.general_chat_presence_tick() to authenticated;

-- ============================================================
-- 9) general_chat_presence_list: YALNIZ staff; satır başına susturma/yasak durumu eklenir
-- ============================================================
create or replace function public.general_chat_presence_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;

  select coalesce(
           jsonb_agg(
             jsonb_build_object(
               'user_id', s.user_id,
               'last_seen', s.last_seen,
               'display_name', s.display_name,
               'username', s.username,
               'avatar_url', s.avatar_url,
               'role', s.role,
               'equipped_cosmetics', s.equipped_cosmetics,
               'muted_until', s.muted_until,
               'mute_reason', s.mute_reason,
               'banned_until', s.banned_until,
               'ban_reason', s.ban_reason
             )
             order by s.role_rank, s.display_name
           ),
           '[]'::jsonb
         )
    into v
    from (
      select gp.user_id,
             gp.last_seen,
             coalesce(p.display_name, p.username, 'Oyuncu') as display_name,
             p.username,
             p.avatar_url,
             coalesce(p.role, 'user') as role,
             p.equipped_cosmetics,
             mu.until_at as muted_until,
             coalesce(mu.reason, '') as mute_reason,
             case when p.chat_banned_until is not null and p.chat_banned_until > now()
                  then p.chat_banned_until else null end as banned_until,
             coalesce(bn.reason, '') as ban_reason,
             case coalesce(p.role, 'user')
               when 'admin' then 0
               when 'moderator' then 1
               else 2
             end as role_rank
        from public.general_chat_presence gp
        join public.profiles p on p.id = gp.user_id
        left join lateral (
          select ms.until_at, ms.reason
            from public.general_chat_sanctions ms
           where ms.user_id = gp.user_id and ms.kind = 'mute' and ms.revoked_at is null and ms.until_at > now()
           order by ms.created_at desc limit 1
        ) mu on true
        left join lateral (
          select ub.reason
            from public.user_bans ub
           where ub.user_id = gp.user_id and ub.chat_only = true and ub.unbanned_at is null and ub.until_at > now()
           order by ub.created_at desc limit 1
        ) bn on true
       where gp.last_seen > now() - interval '70 seconds'
    ) s;

  return coalesce(v, '[]'::jsonb);
end $$;

revoke all on function public.general_chat_presence_list() from public;
revoke all on function public.general_chat_presence_list() from anon;
grant execute on function public.general_chat_presence_list() to authenticated;

-- ============================================================
-- 10) admin_set_ban: hiyerarşi sertleştirme
--     (moderatör admin veya başka moderatörü banlayamaz/cezalandıramaz; kendine işlem yapamaz)
--     Davranış ve audit aynen korunur.
-- ============================================================
create or replace function public.admin_set_ban(p_user uuid, p_minutes int, p_reason text, p_chat_only boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text;
  v_actor_role text;
  v_until timestamptz;
  v_chat boolean := coalesce(p_chat_only, false);
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  select role into v_actor_role from public.profiles where id = auth.uid();
  select role into v_role from public.profiles where id = p_user;
  if v_role is null then raise exception 'target_not_found'; end if;
  if p_user = auth.uid() then raise exception 'self_not_allowed'; end if;
  if v_role = 'admin' then raise exception 'main_admin_protected'; end if;
  -- moderatör yalnız normal kullanıcıya işlem uygulayabilir
  if v_actor_role = 'moderator' and v_role <> 'user' then raise exception 'not_allowed'; end if;
  if p_minutes is null or p_minutes <= 0 then
    if v_chat then
      update public.profiles set chat_banned_until = null where id = p_user;
      update public.user_bans set unbanned_at = now(), unbanned_by = auth.uid()
       where user_id = p_user and chat_only = true and unbanned_at is null;
    else
      update public.profiles set banned_until = null where id = p_user;
      update public.user_bans set unbanned_at = now(), unbanned_by = auth.uid()
       where user_id = p_user and chat_only = false and unbanned_at is null;
    end if;
    perform public.audit_log('unban', p_user, (case when v_chat then 'sohbet yasagi kaldirildi' else 'ban kaldirildi' end) || ' :: ' || coalesce(p_reason, ''));
    return;
  end if;
  v_until := case when p_minutes >= 5256000 then 'infinity'::timestamptz else now() + make_interval(mins => p_minutes) end;
  if v_chat then update public.profiles set chat_banned_until = v_until where id = p_user;
  else update public.profiles set banned_until = v_until where id = p_user; end if;
  update public.user_bans set unbanned_at = now(), unbanned_by = auth.uid()
   where user_id = p_user and chat_only = v_chat and unbanned_at is null;
  insert into public.user_bans(user_id, banned_by, chat_only, reason, until_at)
  values (p_user, auth.uid(), v_chat, p_reason, v_until);
  perform public.audit_log('ban', p_user, 'minutes=' || p_minutes || ' chat_only=' || v_chat || ' ' || coalesce(p_reason, ''));
end $$;

revoke all on function public.admin_set_ban(uuid, int, text, boolean) from public;
revoke all on function public.admin_set_ban(uuid, int, text, boolean) from anon;
grant execute on function public.admin_set_ban(uuid, int, text, boolean) to authenticated;
