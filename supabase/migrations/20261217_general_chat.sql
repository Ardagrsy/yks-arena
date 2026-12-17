-- ============================================================
-- YKS ARENA — GENEL SOHBET (eklemeli migration)
-- Dosya: supabase/migrations/20261217_general_chat.sql
--
-- AMAÇ
--   * Tüm girişli kullanıcıların aynı odada mesajlaştığı ayrı "Genel Sohbet" sayfası.
--   * Yeni tablo: public.general_chat_messages (mevcut mesaj tablolarına DOKUNULMAZ).
--   * Yazma yalnız security definer RPC ile: general_chat_send / general_chat_delete.
--   * Moderatör/admin silmesi mevcut is_staff_auth() + audit_log() altyapısına bağlıdır.
--   * Mevcut moderasyon (enforce_chat / apply_moderation: kelime filtresi, ceza,
--     chat_freeze, chat_banned_until, hesap banı) 'general' alanıyla yeniden kullanılır.
--
-- ETKİLENEN MEVCUT NESNELER
--   * public.chat_freeze: yalnız area CHECK kısıtı 'general' değerini kapsayacak şekilde
--     genişletilir ve 'general' satırı eklenir. Mevcut satırlar/durumlar korunur.
--   * public.admin_delete_message: mevcut dm/clan/room türleri aynen korunarak
--     'general' türü eklenir.
--   * Mevcut tablo verileri (profiles, coin, envanter, store_*, mesajlar vb.) DEĞİŞMEZ.
--
-- GÜVENLİK
--   * RLS açık; yalnız authenticated için SELECT politikası vardır.
--     INSERT/UPDATE/DELETE politikası YOKTUR -> REST'ten doğrudan yazma/silme engellenir.
--   * anon/public yetkileri geri alınır; yalnız authenticated RPC çalıştırabilir.
--   * general_chat_send: giriş -> uzunluk (1..500) -> hız sınırı (2 sn arayla, dakikada 12)
--     -> enforce_chat('general', ...) -> insert.
--   * general_chat_delete: yalnız mesaj sahibi veya is_staff_auth(); aksi 'not_allowed'.
--
-- GERİ DÖNÜŞ (ROLLBACK) PLANI
--   drop function if exists public.general_chat_list(int);
--   drop function if exists public.general_chat_send(text);
--   drop function if exists public.general_chat_delete(uuid);
--   drop table if exists public.general_chat_messages;
--   delete from public.chat_freeze where area = 'general';
--   -- isteğe göre chat_freeze CHECK kısıtını eski hâline al ve admin_delete_message'ın
--   -- 'general' dalını kaldır (mevcut dm/clan/room davranışı değişmez).
--   Not: Geri dönüş yalnız bu migration'ın eklediği genel sohbet verisini etkiler.
--
-- IDEMPOTENT: Tekrar çalıştırılabilir; mevcut veriyi silmez/yeniden yazmaz.
-- ============================================================

-- ============================================================
-- 1) ÖN KONTROL + YENİ TABLO + RLS + REALTIME
-- ============================================================
do $$
declare
  v_missing text[] := array[]::text[];
begin
  if to_regclass('public.profiles') is null then v_missing := array_append(v_missing,'profiles'); end if;
  if to_regclass('public.chat_freeze') is null then v_missing := array_append(v_missing,'chat_freeze'); end if;
  if to_regprocedure('public.enforce_chat(text,text)') is null then v_missing := array_append(v_missing,'function enforce_chat(text,text)'); end if;
  if to_regprocedure('public.is_staff_auth()') is null then v_missing := array_append(v_missing,'function is_staff_auth()'); end if;
  if to_regprocedure('public.audit_log(text,uuid,text)') is null then v_missing := array_append(v_missing,'function audit_log(text,uuid,text)'); end if;
  if cardinality(v_missing) > 0 then
    raise exception 'general_chat on kontrol: eksik nesne: %', array_to_string(v_missing, ', ');
  end if;
end $$;

create table if not exists public.general_chat_messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  content text not null check (char_length(content) between 1 and 500),
  created_at timestamptz not null default now()
);

create index if not exists general_chat_messages_created_idx
  on public.general_chat_messages(created_at desc);
create index if not exists general_chat_messages_sender_idx
  on public.general_chat_messages(sender_id, created_at desc);

alter table public.general_chat_messages enable row level security;

-- Yalnız girişli kullanıcılar okuyabilir. INSERT/UPDATE/DELETE politikası bilinçli olarak YOKTUR.
drop policy if exists general_chat_select_auth on public.general_chat_messages;
create policy general_chat_select_auth on public.general_chat_messages
  for select to authenticated using (true);

revoke all on public.general_chat_messages from public;
revoke all on public.general_chat_messages from anon;
grant select on public.general_chat_messages to authenticated;

do $$ begin
  alter publication supabase_realtime add table public.general_chat_messages;
exception when others then null; end $$;

-- ============================================================
-- 2) chat_freeze: 'general' alanını ekle (mevcut satırlar korunur)
-- ============================================================
do $$
declare
  v_con text;
begin
  select conname into v_con
    from pg_constraint
   where conrelid = 'public.chat_freeze'::regclass
     and contype = 'c'
     and pg_get_constraintdef(oid) ilike '%''room''%'
     and pg_get_constraintdef(oid) ilike '%''dm''%'
   limit 1;
  if v_con is not null then
    execute format('alter table public.chat_freeze drop constraint %I', v_con);
  end if;
  alter table public.chat_freeze
    add constraint chat_freeze_area_check check (area in ('global','clan','dm','room','general'));
  insert into public.chat_freeze(area) values ('general') on conflict (area) do nothing;
end $$;

-- ============================================================
-- 3) RPC'LER: listele / gönder / sil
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
  select coalesce(jsonb_agg(x order by x.created_at asc), '[]'::jsonb) into v
    from (
      select m.id, m.sender_id, m.content, m.created_at,
             coalesce(p.display_name, p.username, 'Oyuncu') as display_name,
             p.username, p.avatar_url, p.role, p.equipped_cosmetics
        from public.general_chat_messages m
        left join public.profiles p on p.id = m.sender_id
       order by m.created_at desc
       limit v_limit
    ) x;
  return coalesce(v, '[]'::jsonb);
end $$;

revoke all on function public.general_chat_list(int) from public;
revoke all on function public.general_chat_list(int) from anon;
grant execute on function public.general_chat_list(int) to authenticated;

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
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if char_length(v_txt) < 1 or char_length(v_txt) > 500 then raise exception 'invalid_content'; end if;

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

create or replace function public.general_chat_delete(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select sender_id into v_owner
    from public.general_chat_messages
   where id = p_id
   for update;
  if v_owner is null then
    return jsonb_build_object('deleted', false, 'reason', 'not_found');
  end if;
  if v_owner <> v_uid and not public.is_staff_auth() then
    raise exception 'not_allowed';
  end if;
  delete from public.general_chat_messages where id = p_id;
  if v_owner <> v_uid then
    perform public.audit_log('delete_message', p_id, 'general');
  end if;
  return jsonb_build_object('deleted', true, 'id', p_id);
end $$;

revoke all on function public.general_chat_delete(uuid) from public;
revoke all on function public.general_chat_delete(uuid) from anon;
grant execute on function public.general_chat_delete(uuid) to authenticated;

-- ============================================================
-- 4) Yönetim: admin_delete_message'a 'general' türünü ekle
--    (mevcut dm / clan / room davranışı aynen korunur)
-- ============================================================
create or replace function public.admin_delete_message(p_kind text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  if p_kind = 'dm' then delete from public.direct_messages where id = p_id;
  elsif p_kind = 'clan' then delete from public.clan_messages where id = p_id;
  elsif p_kind = 'room' then delete from public.study_room_messages where id = p_id;
  elsif p_kind = 'general' then delete from public.general_chat_messages where id = p_id;
  else raise exception 'invalid_kind'; end if;
  perform public.audit_log('delete_message', p_id, p_kind);
end $$;

grant execute on function public.admin_delete_message(text, uuid) to authenticated;
