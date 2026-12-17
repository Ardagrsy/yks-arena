-- YKS ARENA 3.0 sosyal sistem semasi
-- NOT: Bu dosya incelemeden calistirilmamalidir. Once asagidaki kontrol sorgulari ile
-- mevcut tablolarin gercek kolonlari dogrulanmalidir (proje: asmqlxnlftwshlprdfus).
--
-- KONTROL (once bunlari calistir):
--   SELECT column_name,data_type,column_default,is_nullable FROM information_schema.columns
--    WHERE table_schema='public' AND table_name IN ('friendships','direct_messages','profiles')
--    ORDER BY table_name, ordinal_position;
--   SELECT tablename,indexname,indexdef FROM pg_indexes WHERE schemaname='public' AND tablename IN ('friendships','direct_messages');
--   SELECT polname FROM pg_policy WHERE polrelid IN ('public.friendships'::regclass,'public.direct_messages'::regclass);
--
-- Asagidaki blok, kontrol sonucunda kolon adaylarina gore uyarlanir; burada
-- "guvenli varsayim" semasi olarak birakilmistir, dogrudan uygulanmadan once
-- kolon isimleri (orn. sender_id/receiver_id, read_at) gercek semaya gore duzeltilmelidir.

-- 0) Genisletme (mevcut tablolar varsa dokunma, sadece eksik kolonlari ekle)
alter table public.friendships add column if not exists updated_at timestamptz not null default now();
alter table public.direct_messages add column if not exists read_at timestamptz;

-- 1) Bildirimler (yoksa olustur)
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in ('friend_request','friend_accepted','dm','clan_invite','tournament','system')),
  payload jsonb not null default '{}'::jsonb,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists notifications_user_created_idx on public.notifications(user_id, created_at desc);
create index if not exists notifications_user_unread_idx on public.notifications(user_id) where not is_read;

-- 2) Engeller (yoksa olustur)
create table if not exists public.user_blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

-- 3) RLS ac
alter table public.notifications enable row level security;
alter table public.user_blocks enable row level security;
alter table public.friendships enable row level security;
alter table public.direct_messages enable row level security;

-- 4) notifications politikalari: kullanici yalnizca kendi bildirimlerini gorur/gunceller
drop policy if exists notifications_select_own on public.notifications;
create policy notifications_select_own on public.notifications for select to authenticated using (auth.uid() = user_id);
drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
-- insert yalnizca RPC (security definer) uzerinden; dogrudan insert politikasi YOK.

-- 5) user_blocks: kendi blok listen gorunur/eklenir/silinir
drop policy if exists user_blocks_all_own on public.user_blocks;
create policy user_blocks_all_own on public.user_blocks for all to authenticated
  using (auth.uid() = blocker_id) with check (auth.uid() = blocker_id);

-- 6) friendships: satir yalnizca iki tarafca gorulur; durum degisimi RPC ile
drop policy if exists friendships_select_party on public.friendships;
-- KOLON ADLARI gercek semaya gore: requester_id/addressee_id gibi.
-- create policy friendships_select_party on public.friendships for select to authenticated
--   using (auth.uid() = requester_id or auth.uid() = requestee_id);

-- 7) direct_messages: satir yalnizca gonderen/alici tarafindan gorulur; insert RPC ile
-- create policy dm_select_party on public.direct_messages for select to authenticated
--   using (auth.uid() = sender_id or auth.uid() = receiver_id);

-- 8) RPC'ler (security definer, auth.uid() zorunlu)
-- send_friend_request(to_user uuid): kendini ekleyemez, tekrar istek engellenir,
--   blok/engellenme durumunda reddedilir, bildirim uretir.
-- respond_friend_request(from_user uuid, accept boolean): yalnizca alici yanitlayabilir.
-- cancel_friend_request(to_user uuid): gonderen istegi iptal eder.
-- unfriend(other uuid), block_user(other uuid), unblock_user(other uuid)
-- send_dm(to_user uuid, content text): yalnizca arkadaslara, blok durumunda reddeder, bildirim uretir.
-- mark_dm_read(from_user uuid), mark_all_notifications_read()
-- Kolon isimleri gercek semadan dogrulandiktan sonra bu fonksiyonlarin govdeleri yazilmalidir.
