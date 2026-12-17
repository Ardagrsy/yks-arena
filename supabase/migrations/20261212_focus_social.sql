-- YKS ARENA 4.0 migration (hazirlik - bu dosyada calistirilmadi)
-- Once information_schema ile mevcut kolonlar DOGRULANMALIDIR.
-- Bu workspace Supabase'e yazamaz; uygulanması proje sahibinin SQL Editor'undedir.

-- notifications (yoksa olustur) + prefs + follows + study_rooms + study_room_members + study_sessions
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in ('dm','friend_request','friend_accepted','follow','room_invite','task_reminder','study_reminder','goal','clan_invite','tournament','system')),
  payload jsonb not null default '{}'::jsonb,
  dedupe_key text,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);
create unique index if not exists notifications_dedupe_idx on public.notifications(user_id, dedupe_key) where dedupe_key is not null;
create index if not exists notifications_user_idx on public.notifications(user_id, created_at desc);

create table if not exists public.notification_prefs (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  dm boolean not null default true,
  friend_request boolean not null default true,
  friend_accepted boolean not null default true,
  follow boolean not null default true,
  room_invite boolean not null default true,
  task_reminder boolean not null default true,
  study_reminder boolean not null default true,
  goal boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  followee_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, followee_id),
  check (follower_id <> followee_id)
);

create table if not exists public.study_rooms (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  name text not null check (char_length(name) between 2 and 60),
  description text check (char_length(description) <= 300),
  subject text check (char_length(coalesce(subject,'')) <= 80),
  is_public boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.study_room_members (
  room_id uuid not null references public.study_rooms(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','member')),
  joined_at timestamptz not null default now(),
  last_heartbeat timestamptz,
  studying boolean not null default false,
  current_subject text,
  session_started_at timestamptz,
  total_focus_seconds bigint not null default 0,
  primary key (room_id, user_id)
);

create table if not exists public.study_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  subject text,
  topic_id text,
  started_at timestamptz not null,
  ended_at timestamptz,
  duration_seconds bigint not null default 0 check (duration_seconds >= 0),
  created_at timestamptz not null default now()
);
create index if not exists study_sessions_user_idx on public.study_sessions(user_id, started_at desc);

-- RLS
alter table public.notifications enable row level security;
alter table public.notification_prefs enable row level security;
alter table public.follows enable row level security;
alter table public.study_rooms enable row level security;
alter table public.study_room_members enable row level security;
alter table public.study_sessions enable row level security;

drop policy if exists notifications_select_own on public.notifications;
create policy notifications_select_own on public.notifications for select to authenticated using (auth.uid() = user_id);
drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
-- insert: yalnizca security-definer RPC'ler (notify_*). Dogrudan insert politikasi YOKTUR.

drop policy if exists prefs_all_own on public.notification_prefs;
create policy prefs_all_own on public.notification_prefs for all to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists follows_select_all on public.follows;
create policy follows_select_all on public.follows for select to authenticated using (true);
drop policy if exists follows_insert_own on public.follows;
create policy follows_insert_own on public.follows for insert to authenticated with check (auth.uid() = follower_id);
drop policy if exists follows_delete_own on public.follows;
create policy follows_delete_own on public.follows for delete to authenticated using (auth.uid() = follower_id);

drop policy if exists rooms_select_visible on public.study_rooms;
create policy rooms_select_visible on public.study_rooms for select to authenticated using (
  is_public or owner_id = auth.uid() or exists (select 1 from public.study_room_members m where m.room_id = id and m.user_id = auth.uid())
);
drop policy if exists rooms_insert_owner on public.study_rooms;
create policy rooms_insert_owner on public.study_rooms for insert to authenticated with check (auth.uid() = owner_id);
drop policy if exists rooms_update_owner on public.study_rooms;
create policy rooms_update_owner on public.study_rooms for update to authenticated using (auth.uid() = owner_id) with check (auth.uid() = owner_id);
drop policy if exists rooms_delete_owner on public.study_rooms;
create policy rooms_delete_owner on public.study_rooms for delete to authenticated using (auth.uid() = owner_id);

drop policy if exists room_members_select_in_room on public.study_room_members;
create policy room_members_select_in_room on public.study_room_members for select to authenticated using (
  exists (select 1 from public.study_rooms r where r.id = room_id and (r.is_public or r.owner_id = auth.uid() or exists (select 1 from public.study_room_members m2 where m2.room_id = r.id and m2.user_id = auth.uid())))
);
drop policy if exists room_members_insert_own_or_owner on public.study_room_members;
create policy room_members_insert_own_or_owner on public.study_room_members for insert to authenticated with check (
  auth.uid() = user_id or exists (select 1 from public.study_rooms r where r.id = room_id and r.owner_id = auth.uid())
);
drop policy if exists room_members_update_own_or_owner on public.study_room_members;
create policy room_members_update_own_or_owner on public.study_room_members for update to authenticated using (
  auth.uid() = user_id or exists (select 1 from public.study_rooms r where r.id = room_id and r.owner_id = auth.uid())
) with check (auth.uid() = user_id or exists (select 1 from public.study_rooms r where r.id = room_id and r.owner_id = auth.uid()));
drop policy if exists room_members_delete_own_or_owner on public.study_room_members;
create policy room_members_delete_own_or_owner on public.study_room_members for delete to authenticated using (
  auth.uid() = user_id or exists (select 1 from public.study_rooms r where r.id = room_id and r.owner_id = auth.uid())
);

drop policy if exists study_sessions_all_own on public.study_sessions;
create policy study_sessions_all_own on public.study_sessions for all to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Bildirim uretimi (security definer, dedupe + tercih kontrolu)
create or replace function public.notify_user(p_user uuid, p_type text, p_payload jsonb, p_dedupe text default null)
returns void language plpgsql security definer set search_path = public as $$
declare pref record;
begin
  if p_user is null or p_user = auth.uid() then return; end if;
  select * into pref from public.notification_prefs where user_id = p_user;
  if pref is not null then
    if p_type = 'dm' and not pref.dm then return; end if;
    if p_type = 'friend_request' and not pref.friend_request then return; end if;
    if p_type = 'friend_accepted' and not pref.friend_accepted then return; end if;
    if p_type = 'follow' and not pref.follow then return; end if;
    if p_type = 'room_invite' and not pref.room_invite then return; end if;
    if p_type = 'task_reminder' and not pref.task_reminder then return; end if;
    if p_type = 'study_reminder' and not pref.study_reminder then return; end if;
    if p_type = 'goal' and not pref.goal then return; end if;
  end if;
  insert into public.notifications(user_id, type, payload, dedupe_key)
  values (p_user, p_type, coalesce(p_payload,'{}'::jsonb), p_dedupe)
  on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
end $$;

-- study_rooms realtime icin publication (varsa hata vermez)
alter publication supabase_realtime add table public.study_room_members;
alter publication supabase_realtime add table public.notifications;
alter publication supabase_realtime add table public.follows;
