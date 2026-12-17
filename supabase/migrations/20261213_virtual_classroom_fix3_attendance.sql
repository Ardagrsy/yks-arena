-- YKS ARENA 4.3 fix3: yoklama (ogretmen sorar, uye 10 sn icinde Evet/Hayir; sure dolarsa yok)
-- Mevcut veri silinmez; study_room_members'a 3 kolon eklenir.

alter table public.study_room_members add column if not exists attendance_request_at timestamptz;
alter table public.study_room_members add column if not exists attendance_present boolean;
alter table public.study_room_members add column if not exists attendance_answered_at timestamptz;

-- Ogretmen/sahip yoklamayi baslatir: tum uyelerde reset + ayni an "soruldu" zamani stamp'lenir
create or replace function public.room_attendance_start(p_room uuid)
returns timestamptz language plpgsql security definer set search_path = public as $$
declare v_now timestamptz := now();
begin
  if not public.is_room_owner(p_room) then raise exception 'only_owner'; end if;
  update public.study_room_members
     set attendance_request_at = v_now, attendance_present = null, attendance_answered_at = null
   where room_id = p_room;
  return v_now;
end $$;
grant execute on function public.room_attendance_start(uuid) to authenticated;

-- Uye cevabi: yalnizca baslatilmis ve 12 sn icindeyse kabul (istemci 10 sn sayac gosterir)
create or replace function public.room_attendance_answer(p_room uuid, p_present boolean)
returns boolean language plpgsql security definer set search_path = public as $$
declare v_req timestamptz; v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if not public.is_room_member(p_room) then raise exception 'not_member'; end if;
  select attendance_request_at into v_req from public.study_room_members where room_id = p_room and user_id = v_uid;
  if v_req is null then return false; end if;
  if now() > v_req + interval '12 seconds' then return false; end if;
  update public.study_room_members
     set attendance_present = p_present, attendance_answered_at = now()
   where room_id = p_room and user_id = v_uid;
  return true;
end $$;
grant execute on function public.room_attendance_answer(uuid, boolean) to authenticated;
