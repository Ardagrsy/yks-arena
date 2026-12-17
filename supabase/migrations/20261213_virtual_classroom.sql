-- YKS ARENA 4.3 migration: sanal sinif (koltuk 1-12, oda kodu/sifresi, duyuru, oda sohbeti, oda kronometresi)
-- Onceki migration'lar uygulandiysa bunu da calistir. Mevcut veri silinmez; study_rooms/study_room_members genisletilir.

-- ---------- Guvenlik fonksiyonlari (fix migration ile ayni; yoksa olustur) ----------
create or replace function public.is_room_member(p_room uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.study_room_members m where m.room_id = p_room and m.user_id = auth.uid());
$$;
create or replace function public.is_room_owner(p_room uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.study_rooms r where r.id = p_room and r.owner_id = auth.uid());
$$;

-- ---------- study_rooms genisletme ----------
alter table public.study_rooms add column if not exists invite_code text;
alter table public.study_rooms add column if not exists announcement text;
alter table public.study_rooms add column if not exists goal text;
alter table public.study_rooms add column if not exists topic text;
alter table public.study_rooms add column if not exists timer_running boolean not null default false;
alter table public.study_rooms add column if not exists timer_started_at timestamptz;
alter table public.study_rooms add column if not exists timer_accum_seconds bigint not null default 0;
update public.study_rooms set invite_code = upper(substr(replace(gen_random_uuid()::text,'-',''),1,8))
 where invite_code is null;
alter table public.study_rooms alter column invite_code set not null;
create unique index if not exists study_rooms_invite_code_idx on public.study_rooms(invite_code);

-- ---------- study_room_members: koltuk ----------
alter table public.study_room_members add column if not exists seat_number int;
alter table public.study_room_members drop constraint if exists study_room_members_seat_range;
alter table public.study_room_members add constraint study_room_members_seat_range
  check (seat_number is null or (seat_number between 1 and 12));
create unique index if not exists study_room_members_seat_uidx
  on public.study_room_members(room_id, seat_number) where seat_number is not null;

-- ---------- Oda sifresi ayri tabloda (hash hicbir SELECT ile sizmaz) ----------
create extension if not exists pgcrypto;
create table if not exists public.study_room_passwords (
  room_id uuid primary key references public.study_rooms(id) on delete cascade,
  password_hash text not null,
  updated_at timestamptz not null default now()
);
alter table public.study_room_passwords enable row level security;
-- Politika YOK: yalnizca security-definer RPC'ler erisir.

-- ---------- Oda sohbeti ----------
create table if not exists public.study_room_messages (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.study_rooms(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  content text not null check (char_length(content) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index if not exists study_room_messages_room_idx on public.study_room_messages(room_id, created_at);
alter table public.study_room_messages enable row level security;
drop policy if exists room_messages_select_member on public.study_room_messages;
create policy room_messages_select_member on public.study_room_messages for select to authenticated
  using (public.is_room_member(room_id));
-- Insert yalnizca send_room_message RPC'si ile.

-- ---------- Oda olusturma (sahip + koltuk 1 + kod + sifre hash) ----------
create or replace function public.create_virtual_room(
  p_name text, p_description text, p_lesson text, p_topic text, p_goal text, p_public boolean, p_password text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_room uuid; v_code text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_name is null or char_length(trim(p_name)) < 2 then raise exception 'invalid_room_name'; end if;
  v_code := upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
  insert into public.study_rooms(owner_id, name, description, subject, topic, goal, is_public, invite_code)
  values (v_uid, trim(p_name), nullif(p_description,''), nullif(p_lesson,''), nullif(p_topic,''), nullif(p_goal,''), coalesce(p_public,true), v_code)
  returning id into v_room;
  insert into public.study_room_members(room_id, user_id, role, seat_number, studying, last_heartbeat)
  values (v_room, v_uid, 'owner', 1, false, now());
  if p_password is not null and char_length(p_password) >= 4 then
    insert into public.study_room_passwords(room_id, password_hash)
    values (v_room, crypt(p_password, gen_salt('bf')));
  end if;
  return jsonb_build_object('id', v_room, 'invite_code', v_code);
end $$;

-- ---------- Katilim (kapasite 12 backend'de; ozel oda: uye davet/sifre/kod) ----------
create or replace function public.join_virtual_room(p_room uuid, p_password text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_room public.study_rooms%rowtype; v_hash text; v_count int;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select * into v_room from public.study_rooms where id = p_room;
  if not found then raise exception 'room_not_found'; end if;
  if exists (select 1 from public.study_room_members where room_id = p_room and user_id = v_uid) then
    return p_room; -- zaten uye (davetle eklenmis olabilir)
  end if;
  select count(*) into v_count from public.study_room_members where room_id = p_room;
  if v_count >= 12 then raise exception 'room_full'; end if;
  if not v_room.is_public and v_room.owner_id <> v_uid then
    select password_hash into v_hash from public.study_room_passwords where room_id = p_room;
    if v_hash is not null then
      if p_password is null or crypt(p_password, v_hash) <> v_hash then raise exception 'wrong_password'; end if;
    else
      raise exception 'invite_required';
    end if;
  end if;
  insert into public.study_room_members(room_id, user_id, role, studying, last_heartbeat)
  values (p_room, v_uid, 'member', false, now())
  on conflict (room_id, user_id) do nothing;
  return p_room;
end $$;

create or replace function public.join_room_by_code(p_code text, p_password text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_room uuid;
begin
  select id into v_room from public.study_rooms where invite_code = upper(trim(p_code));
  if v_room is null then raise exception 'code_not_found'; end if;
  return public.join_virtual_room(v_room, p_password);
end $$;

-- ---------- Koltuk secimi (tek koltuk kisiti unique index ile) ----------
create or replace function public.assign_room_seat(p_room uuid, p_seat int)
returns int language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_seat is null or p_seat < 1 or p_seat > 12 then raise exception 'invalid_seat'; end if;
  if not public.is_room_member(p_room) then raise exception 'not_member'; end if;
  if exists (select 1 from public.study_room_members where room_id = p_room and seat_number = p_seat and user_id <> v_uid) then
    raise exception 'seat_taken';
  end if;
  update public.study_room_members set seat_number = p_seat where room_id = p_room and user_id = v_uid;
  return p_seat;
end $$;

-- ---------- Oda guncelleme (sahip): duyuru/aciklama/hedef/sifre ----------
create or replace function public.update_virtual_room(
  p_room uuid, p_description text default null, p_announcement text default null,
  p_goal text default null, p_password text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_room_owner(p_room) then raise exception 'only_owner'; end if;
  update public.study_rooms set
    description = coalesce(p_description, description),
    announcement = coalesce(p_announcement, announcement),
    goal = coalesce(p_goal, goal),
    updated_at = now()
  where id = p_room;
  if p_password is not null and char_length(p_password) >= 4 then
    insert into public.study_room_passwords(room_id, password_hash)
    values (p_room, crypt(p_password, gen_salt('bf')))
    on conflict (room_id) do update set password_hash = excluded.password_hash, updated_at = now();
  end if;
end $$;

-- ---------- Davet: sahip uye ekler (davetli dogrudan giris yapabilir) ----------
create or replace function public.invite_room_member(p_room uuid, p_user uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_count int; v_name text;
begin
  if not public.is_room_owner(p_room) then raise exception 'only_owner'; end if;
  if p_user is null or p_user = auth.uid() then raise exception 'invalid_user'; end if;
  if exists (select 1 from public.study_room_members where room_id = p_room and user_id = p_user) then
    return;
  end if;
  select count(*) into v_count from public.study_room_members where room_id = p_room;
  if v_count >= 12 then raise exception 'room_full'; end if;
  insert into public.study_room_members(room_id, user_id, role, studying, last_heartbeat)
  values (p_room, p_user, 'member', false, now());
  select display_name into v_name from public.profiles where id = auth.uid();
  perform public.notify_user(p_user, 'room_invite',
    jsonb_build_object('from_user', auth.uid(), 'from_name', coalesce(v_name,''), 'room_id', p_room),
    'roominvite_' || p_room || '_' || p_user || '_' || extract(epoch from now())::bigint);
end $$;

create or replace function public.kick_room_member(p_room uuid, p_user uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_room_owner(p_room) then raise exception 'only_owner'; end if;
  if p_user = auth.uid() then raise exception 'invalid_user'; end if;
  delete from public.study_room_members where room_id = p_room and user_id = p_user;
end $$;

-- ---------- Oda kronometresi (tumba sinif ortak; uyeler baslat/duraklat/bitir) ----------
create or replace function public.room_timer_control(p_room uuid, p_action text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_r public.study_rooms%rowtype; v_accum bigint;
begin
  if not public.is_room_member(p_room) then raise exception 'not_member'; end if;
  select * into v_r from public.study_rooms where id = p_room;
  if p_action = 'start' then
    if not v_r.timer_running then
      update public.study_rooms set timer_running = true, timer_started_at = now() where id = p_room;
    end if;
  elsif p_action = 'pause' then
    if v_r.timer_running then
      v_accum := v_r.timer_accum_seconds + greatest(0, extract(epoch from (now() - v_r.timer_started_at))::bigint);
      update public.study_rooms set timer_running = false, timer_started_at = null, timer_accum_seconds = v_accum where id = p_room;
    end if;
  elsif p_action = 'finish' then
    if v_r.timer_running then
      v_accum := v_r.timer_accum_seconds + greatest(0, extract(epoch from (now() - v_r.timer_started_at))::bigint);
    else v_accum := v_r.timer_accum_seconds; end if;
    update public.study_rooms set timer_running = false, timer_started_at = null, timer_accum_seconds = 0 where id = p_room;
    return jsonb_build_object('finished_seconds', v_accum);
  else raise exception 'invalid_action'; end if;
  select timer_running, timer_accum_seconds, timer_started_at into v_r.timer_running, v_r.timer_accum_seconds, v_r.timer_started_at
    from public.study_rooms where id = p_room;
  return jsonb_build_object('running', v_r.timer_running, 'accum_seconds', v_r.timer_accum_seconds, 'started_at', v_r.timer_started_at);
end $$;

-- ---------- Bireysel sure: bitirince toplama ekle ----------
create or replace function public.room_add_focus(p_room uuid, p_seconds bigint)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_room_member(p_room) then raise exception 'not_member'; end if;
  if p_seconds is null or p_seconds < 0 or p_seconds > 86400 then raise exception 'invalid_seconds'; end if;
  update public.study_room_members
     set total_focus_seconds = total_focus_seconds + p_seconds, studying = false, last_heartbeat = now()
   where room_id = p_room and user_id = auth.uid();
end $$;

-- ---------- Oda sohbeti gonderme (yalnizca uyeler; RPC ile) ----------
create or replace function public.send_room_message(p_room uuid, p_content text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_txt text := trim(coalesce(p_content,''));
begin
  if not public.is_room_member(p_room) then raise exception 'not_member'; end if;
  if char_length(v_txt) < 1 or char_length(v_txt) > 2000 then raise exception 'invalid_content'; end if;
  insert into public.study_room_messages(room_id, sender_id, content) values (p_room, auth.uid(), v_txt)
  returning id into v_id;
  return v_id;
end $$;

-- ---------- Realtime ----------
do $$ begin alter publication supabase_realtime add table public.study_room_messages; exception when others then null; end $$;
do $$ begin alter publication supabase_realtime add table public.study_rooms; exception when others then null; end $$;
