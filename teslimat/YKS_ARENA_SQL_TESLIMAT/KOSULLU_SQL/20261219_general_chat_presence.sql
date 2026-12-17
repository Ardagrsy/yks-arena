-- ============================================================
-- YKS ARENA — GENEL SOHBET: ÇEVRİMİÇİ KATILIMCILAR (presence)
-- Dosya: supabase/migrations/20261219_general_chat_presence.sql
--
-- AMAÇ
--   * Genel Sohbet'te çevrimiçi katılımcı sayısı (herkese) ve katılımcı listesi
--     (YALNIZ admin/moderatör) — gerçek zamanlı, sunucu doğrulamalı.
--   * Yeni tablo: public.general_chat_presence (kullanıcı başına tek satır + last_seen).
--   * Neden Realtime Presence değil? Presence anahtarı ve içeriği istemci tarafından
--     belirlenir (başka kullanıcı gibi görünmek / sayı şişirmek mümkün) ve RLS ile
--     "normal kullanıcı sayıyı görsün ama listeyi görmesin" ayrımı güvenli biçimde
--     yapılamaz. Bu yüzden çevrimiçilik sunucu saatli heartbeat ile tabloda tutulur;
--     liste RLS + RPC ile yalnız staff'e açıktır, realtime güncellemeler mevcut
--     supabase_realtime yayınını kullanır.
--
-- GİZLİLİK / GÜVENLİK
--   * Tabloda RLS açık; SELECT politikası yalnız is_staff_auth(). Normal kullanıcı
--     satırları ne REST ile ne realtime ile göremez. Tabloda yazma yetkisi YOKTUR.
--   * tick / leave / count: girişli herkes; yalnız auth.uid() satırını yazar/siler;
--     count yalnız sayı döner (isim/ID dönmez).
--   * list: is_staff_auth() değilse 'staff_only' fırlatır. Ad, kullanıcı adı, avatar,
--     rol ve kozmetikler profiles tablosundan (sunucu tarafı, güvenilir) gelir.
--   * Çevrimiçi ölçütü: last_seen > now() - interval '70 seconds'.
--     Sayfadan çıkışta/sekme kapanışında istemci presence_leave çağırır (anında düşer).
--     Uygulama çökerse/bağlantı koparsa kayıt en geç 70 sn içinde listeden düşer.
--     (35 sn -> 70 sn: aynı cihazda iki sekme/hesap arasında geçiş yapan kullanıcı ve
--     arka planda zamanlayıcıları yavaşlatılan sekmeler yanlışlıkla 'çevrimdışı' sayılmasın.)
--     tick, 1 günden eski artık satırları temizler (kullanıcı başına tek satır).
--
-- MEVCUT VERİ
--   * general_chat_messages, profiles, coin/envanter/mağaza tabloları ve RPC'lerine
--     DOKUNULMAZ. DROP TABLE / TRUNCATE / mevcut veri silme YOKTUR.
--   * Yalnız yeni tablo + dört yardımcı fonksiyon eklenir.
--
-- GERİ DÖNÜŞ (ROLLBACK) PLANI
--   drop function if exists public.general_chat_presence_list();
--   drop function if exists public.general_chat_presence_count();
--   drop function if exists public.general_chat_presence_leave();
--   drop function if exists public.general_chat_presence_tick();
--   drop table if exists public.general_chat_presence;
--
-- IDEMPOTENT: Tekrar çalıştırılabilir; mevcut veriyi silmez/yeniden yazmaz.
-- Ön koşul: 20261217_general_chat.sql (canlıda uygulandı).
-- ============================================================

-- 0) ÖN KONTROL
do $$
begin
  if to_regclass('public.profiles') is null then
    raise exception 'presence on kontrol: public.profiles bulunamadi';
  end if;
  if to_regprocedure('public.is_staff_auth()') is null then
    raise exception 'presence on kontrol: public.is_staff_auth() bulunamadi';
  end if;
end $$;

-- 1) TABLO + İNDEKS + RLS
create table if not exists public.general_chat_presence (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  last_seen timestamptz not null default now()
);

create index if not exists general_chat_presence_last_seen_idx
  on public.general_chat_presence(last_seen desc);

alter table public.general_chat_presence enable row level security;

-- Yalnız admin/moderatör okuyabilir (hem REST hem realtime postgres_changes).
drop policy if exists general_chat_presence_staff_read on public.general_chat_presence;
create policy general_chat_presence_staff_read on public.general_chat_presence
  for select to authenticated using (public.is_staff_auth());

-- Tabloya doğrudan yazma yok; yazma yalnız aşağıdaki security definer RPC'lerle.
revoke all on public.general_chat_presence from public;
revoke all on public.general_chat_presence from anon;
revoke all on public.general_chat_presence from authenticated;
grant select on public.general_chat_presence to authenticated; -- RLS: yalnız staff

-- Mevcut realtime yayınına ekle (tekrar ekleme sessizce yok sayılır).
do $$ begin
  alter publication supabase_realtime add table public.general_chat_presence;
exception when others then null; end $$;

-- 2) KALP ATIŞI: kullanıcıyı çevrimiçi işaretler, güncel toplam sayıyı döndürür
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

-- 3) AYRILMA: kullanıcının kendi kaydını siler (sayfadan ayrılma / arka plan)
create or replace function public.general_chat_presence_leave()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then return; end if;
  delete from public.general_chat_presence where user_id = v_uid;
end $$;

-- 4) SAYAÇ: girişli herkes çevrimiçi sayısını alabilir (isim/ID dönmez)
create or replace function public.general_chat_presence_count()
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select case
    when auth.uid() is null then 0
    else (
      select count(*)::integer
        from public.general_chat_presence
       where last_seen > now() - interval '70 seconds'
    )
  end;
$$;

-- 5) LİSTE: YALNIZ admin/moderatör. Profil/rol verisi sunucudan gelir.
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
               'equipped_cosmetics', s.equipped_cosmetics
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
             case coalesce(p.role, 'user')
               when 'admin' then 0
               when 'moderator' then 1
               else 2
             end as role_rank
        from public.general_chat_presence gp
        join public.profiles p on p.id = gp.user_id
       where gp.last_seen > now() - interval '70 seconds'
    ) s;

  return coalesce(v, '[]'::jsonb);
end $$;

-- 6) YETKİLER: yalnız girişli kullanıcılar çağırabilir
revoke all on function public.general_chat_presence_tick() from public;
revoke all on function public.general_chat_presence_tick() from anon;
grant execute on function public.general_chat_presence_tick() to authenticated;

revoke all on function public.general_chat_presence_leave() from public;
revoke all on function public.general_chat_presence_leave() from anon;
grant execute on function public.general_chat_presence_leave() to authenticated;

revoke all on function public.general_chat_presence_count() from public;
revoke all on function public.general_chat_presence_count() from anon;
grant execute on function public.general_chat_presence_count() to authenticated;

revoke all on function public.general_chat_presence_list() from public;
revoke all on function public.general_chat_presence_list() from anon;
grant execute on function public.general_chat_presence_list() to authenticated;
