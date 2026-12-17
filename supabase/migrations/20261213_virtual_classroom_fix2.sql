-- YKS ARENA 4.3 fix2: ogretmen masasi koltugu (0), koltuk tasima fix, ortak sure SADECE hoca/sahip
-- Mevcut veri silinmez. Bu dosyayi SQL Editor'de calistir.

-- 0..12 araligi (0 = ogretmen masasi)
alter table public.study_room_members drop constraint if exists study_room_members_seat_range;
alter table public.study_room_members add constraint study_room_members_seat_range
  check (seat_number is null or (seat_number between 0 and 12));
create unique index if not exists study_room_members_seat_uidx
  on public.study_room_members(room_id, seat_number) where seat_number is not null;

-- Mevcut odalarda sahibi ogretmen masasina (0) tasi (0 bos ise)
update public.study_room_members m
set seat_number = 0
where m.role = 'owner'
  and not exists (select 1 from public.study_room_members x where x.room_id = m.room_id and x.seat_number = 0);

-- Koltuk atama: once bosalt sonra ata (kendi eski koltuguyla unique cakismasi onlenir; ust uste oturma engellenir)
create or replace function public.assign_room_seat(p_room uuid, p_seat int)
returns int language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_seat is null or p_seat < 0 or p_seat > 12 then raise exception 'invalid_seat'; end if;
  if not public.is_room_member(p_room) then raise exception 'not_member'; end if;
  if exists (select 1 from public.study_room_members where room_id = p_room and seat_number = p_seat and user_id <> v_uid) then
    raise exception 'seat_taken';
  end if;
  update public.study_room_members set seat_number = null where room_id = p_room and user_id = v_uid and seat_number is not null;
  update public.study_room_members set seat_number = p_seat where room_id = p_room and user_id = v_uid;
  return p_seat;
end $$;
grant execute on function public.assign_room_seat(uuid, int) to authenticated;

-- Yeni sinifta sahip ogretmen masasina (0) otomatik oturur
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
  values (v_room, v_uid, 'owner', 0, false, now());
  if p_password is not null and char_length(p_password) >= 4 then
    insert into public.study_room_passwords(room_id, password_hash)
    values (v_room, crypt(p_password, gen_salt('bf')));
  end if;
  return jsonb_build_object('id', v_room, 'invite_code', v_code);
end $$;
grant execute on function public.create_virtual_room(text,text,text,text,text,boolean,text) to authenticated;

-- Ortak sure: SADECE hoca/sahip baslatir, duraklatir, bitirir
create or replace function public.room_timer_control(p_room uuid, p_action text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_r public.study_rooms%rowtype; v_accum bigint;
begin
  if not public.is_room_owner(p_room) then raise exception 'only_owner'; end if;
  select * into v_r from public.study_rooms where id = p_room;
  if not found then raise exception 'room_not_found'; end if;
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
    return jsonb_build_object('finished_seconds', v_accum, 'running', false, 'accum_seconds', 0, 'started_at', null, 'timer_running', false, 'timer_started_at', null, 'timer_accum_seconds', 0);
  else raise exception 'invalid_action'; end if;
  select timer_running, timer_accum_seconds, timer_started_at into v_r.timer_running, v_r.timer_accum_seconds, v_r.timer_started_at
    from public.study_rooms where id = p_room;
  return jsonb_build_object('running', v_r.timer_running, 'accum_seconds', v_r.timer_accum_seconds, 'started_at', v_r.timer_started_at, 'timer_running', v_r.timer_running, 'timer_started_at', v_r.timer_started_at, 'timer_accum_seconds', v_r.timer_accum_seconds);
end $$;
grant execute on function public.room_timer_control(uuid, text) to authenticated;

-- fix2b: dogrudan (RPC disi) guncellemeler icin guvenlik agi (hepsi RLS icinde)
-- Sahip odasini dogrudan guncelleyebilir (ortak sure yedegi): timer kolonlarini sadece sahip degistirir
drop policy if exists rooms_update_owner_timer on public.study_rooms;
create policy rooms_update_owner_timer on public.study_rooms for update to authenticated
  using (auth.uid() = owner_id) with check (auth.uid() = owner_id);
-- Uye kendi koltugunu dogrudan guncelleyebilir (yedek yol; unique index ust uste oturmayi engeller)
drop policy if exists room_members_update_seat_own on public.study_room_members;
create policy room_members_update_seat_own on public.study_room_members for update to authenticated
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
