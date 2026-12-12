-- YKS ARENA 4.2 migration: calisma odasi RPC'leri + takip kuralli mesaj izinleri
-- Onceki iki migration uygulandiysa bunu da calistir. Mevcut veri silinmez.
-- direct_messages'a dogrudan INSERT politikalari kaldirilir; gonderim yalnizca
-- send_dm_secure RPC'si (security definer) uzerinden, takip kurallariyla olur.

-- ---------- Bildirim turleri genisletme (dm_request vb.) ----------
do $$
declare cname text;
begin
  select conname into cname from pg_constraint
   where conrelid = 'public.notifications'::regclass and contype = 'c'
     and pg_get_constraintdef(oid) ilike '%friend_request%';
  if cname is not null then
    execute format('alter table public.notifications drop constraint %I', cname);
  end if;
  alter table public.notifications add constraint notifications_type_check
    check (type in ('dm','dm_request','dm_request_accepted','friend_request','friend_accepted','follow','room_invite','task_reminder','study_reminder','goal','clan_invite','tournament','system'));
exception when others then null;
end $$;

-- ---------- user_blocks (yoksa olustur; istemci zaten kullaniyor) ----------
create table if not exists public.user_blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
alter table public.user_blocks enable row level security;
drop policy if exists user_blocks_all_own on public.user_blocks;
create policy user_blocks_all_own on public.user_blocks for all to authenticated
  using (auth.uid() = blocker_id) with check (auth.uid() = blocker_id);

-- ---------- Mesaj istekleri ----------
create table if not exists public.message_requests (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  receiver_id uuid not null references public.profiles(id) on delete cascade,
  first_message text not null check (char_length(first_message) between 1 and 2000),
  status text not null default 'pending' check (status in ('pending','accepted','rejected')),
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  unique (sender_id, receiver_id),
  check (sender_id <> receiver_id)
);
create index if not exists message_requests_receiver_idx on public.message_requests(receiver_id, status, created_at desc);
alter table public.message_requests enable row level security;
-- Okuma yalnizca iki tarafa; yazma yalnizca RPC (definer). Dogrudan insert/update politikasi YOK.
drop policy if exists message_requests_select_party on public.message_requests;
create policy message_requests_select_party on public.message_requests for select to authenticated
  using (auth.uid() = sender_id or auth.uid() = receiver_id);

-- ---------- Oda RPC'leri ----------
create or replace function public.create_study_room(p_name text, p_description text, p_subject text, p_public boolean)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_room uuid; v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_name is null or char_length(trim(p_name)) < 2 then raise exception 'invalid_room_name'; end if;
  insert into public.study_rooms(owner_id, name, description, subject, is_public)
  values (v_uid, trim(p_name), nullif(p_description,''), nullif(p_subject,''), coalesce(p_public, true))
  returning id into v_room;
  insert into public.study_room_members(room_id, user_id, role, studying, last_heartbeat)
  values (v_room, v_uid, 'owner', false, now())
  on conflict (room_id, user_id) do nothing;
  return v_room;
end $$;

create or replace function public.join_study_room(p_room uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_room public.study_rooms%rowtype;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select * into v_room from public.study_rooms where id = p_room;
  if not found then raise exception 'room_not_found'; end if;
  if exists (select 1 from public.study_room_members where room_id = p_room and user_id = v_uid) then
    return p_room; -- zaten uye (davetle eklenmis olabilir)
  end if;
  if not v_room.is_public and v_room.owner_id <> v_uid then
    raise exception 'invite_required';
  end if;
  insert into public.study_room_members(room_id, user_id, role, studying, last_heartbeat)
  values (p_room, v_uid, case when v_room.owner_id = v_uid then 'owner' else 'member' end, false, now())
  on conflict (room_id, user_id) do nothing;
  return p_room;
end $$;

create or replace function public.leave_study_room(p_room uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_owner uuid;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select owner_id into v_owner from public.study_rooms where id = p_room;
  if not found then return; end if;
  if v_owner = v_uid then
    delete from public.study_rooms where id = p_room; -- uyeler cascade silinir
  else
    delete from public.study_room_members where room_id = p_room and user_id = v_uid;
  end if;
end $$;

-- ---------- Mesaj gonderme: takip kurallari (A/B/C) ----------
create or replace function public.send_dm_secure(p_to uuid, p_content text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_me uuid := auth.uid();
  v_txt text := trim(coalesce(p_content,''));
  v_i_follow boolean; v_they_follow boolean; v_accepted boolean;
  v_req public.message_requests%rowtype; v_msg uuid; v_name text;
begin
  if v_me is null then raise exception 'auth_required'; end if;
  if p_to is null or p_to = v_me then raise exception 'invalid_recipient'; end if;
  if char_length(v_txt) < 1 or char_length(v_txt) > 2000 then raise exception 'invalid_content'; end if;
  if exists (select 1 from public.user_blocks where (blocker_id = v_me and blocked_id = p_to) or (blocker_id = p_to and blocked_id = v_me)) then
    raise exception 'blocked';
  end if;
  select exists (select 1 from public.follows where follower_id = v_me and followee_id = p_to) into v_i_follow;
  select exists (select 1 from public.follows where follower_id = p_to and followee_id = v_me) into v_they_follow;
  select exists (select 1 from public.message_requests
                  where status = 'accepted'
                    and ((sender_id = v_me and receiver_id = p_to) or (sender_id = p_to and receiver_id = v_me))) into v_accepted;
  select display_name into v_name from public.profiles where id = v_me;

  -- A) karsilikli takip veya kabul edilmis istek -> dogrudan DM
  if (v_i_follow and v_they_follow) or v_accepted then
    insert into public.direct_messages(sender_id, receiver_id, content)
    values (v_me, p_to, v_txt) returning id into v_msg;
    perform public.notify_user(p_to, 'dm',
      jsonb_build_object('from_user', v_me, 'from_name', coalesce(v_name,''), 'preview', left(v_txt,60), 'message_id', v_msg),
      'dm_' || v_me || '_' || p_to || '_' || v_msg);
    return jsonb_build_object('mode','dm','message_id',v_msg);
  end if;

  -- B) tek tarafli takip (ben onu takip ediyorum) -> mesaj istegi; bekleyen istek varken yeni mesaj yok
  if v_i_follow and not v_they_follow then
    select * into v_req from public.message_requests where sender_id = v_me and receiver_id = p_to;
    if found and v_req.status = 'pending' then
      raise exception 'request_pending';
    end if;
    if found and v_req.status = 'rejected' then
      update public.message_requests set first_message = v_txt, status = 'pending',
             created_at = now(), responded_at = null
       where id = v_req.id;
    elsif not found then
      insert into public.message_requests(sender_id, receiver_id, first_message) values (v_me, p_to, v_txt);
    else -- accepted zaten yukarida dm dondugu icin buraya gelmez
      raise exception 'request_pending';
    end if;
    perform public.notify_user(p_to, 'dm_request',
      jsonb_build_object('from_user', v_me, 'from_name', coalesce(v_name,''), 'preview', left(v_txt,60)),
      'dmreq_' || v_me || '_' || p_to || '_' || extract(epoch from now())::bigint);
    return jsonb_build_object('mode','request');
  end if;

  -- C) hicbir takip yok (ben onu takip etmiyorum) -> izin yok
  raise exception 'no_follow';
end $$;

create or replace function public.respond_message_request(p_from uuid, p_accept boolean)
returns void language plpgsql security definer set search_path = public as $$
declare v_me uuid := auth.uid(); v_req public.message_requests%rowtype; v_name text;
begin
  if v_me is null then raise exception 'auth_required'; end if;
  select * into v_req from public.message_requests
   where sender_id = p_from and receiver_id = v_me and status = 'pending';
  if not found then raise exception 'request_not_found'; end if;
  select display_name into v_name from public.profiles where id = v_me;
  if p_accept then
    update public.message_requests set status = 'accepted', responded_at = now() where id = v_req.id;
    insert into public.direct_messages(sender_id, receiver_id, content)
    values (v_req.sender_id, v_me, v_req.first_message);
    perform public.notify_user(p_from, 'dm_request_accepted',
      jsonb_build_object('from_user', v_me, 'from_name', coalesce(v_name,'')),
      'dmreqacc_' || v_req.sender_id || '_' || v_me);
  else
    update public.message_requests set status = 'rejected', responded_at = now() where id = v_req.id;
  end if;
end $$;

-- Eski send_dm cagrilarini da ayni kurallara bagla (varsa govde degisir)
create or replace function public.send_dm(to_user uuid, content text)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform public.send_dm_secure(to_user, content);
end $$;

-- ---------- direct_messages: dogrudan INSERT kapat ----------
alter table public.direct_messages add column if not exists read_at timestamptz;
do $$
declare r record;
begin
  for r in select policyname from pg_policies
            where schemaname = 'public' and tablename = 'direct_messages' and cmd = 'INSERT'
  loop
    execute format('drop policy %I on public.direct_messages', r.policyname);
  end loop;
end $$;
revoke insert on public.direct_messages from authenticated, anon;

-- ---------- Realtime: mesaj istekleri ----------
do $$
begin
  alter publication supabase_realtime add table public.message_requests;
exception when others then null;
end $$;
