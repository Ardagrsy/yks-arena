-- YKS ARENA 4.1 duzeltme migration'i (1. migration uygulandiysa bunu da calistir)
-- Amac: study_room_members RLS politikasindaki oz-yinelemeyi (42P17 infinite recursion)
-- guvenlik fonksiyonlari ile kaldir. Mevcut veri silinmez.

create or replace function public.is_room_member(p_room uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.study_room_members m where m.room_id = p_room and m.user_id = auth.uid());
$$;

create or replace function public.is_room_owner(p_room uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.study_rooms r where r.id = p_room and r.owner_id = auth.uid());
$$;

drop policy if exists rooms_select_visible on public.study_rooms;
create policy rooms_select_visible on public.study_rooms for select to authenticated using (
  is_public or owner_id = auth.uid() or public.is_room_member(id)
);

drop policy if exists room_members_select_in_room on public.study_room_members;
create policy room_members_select_in_room on public.study_room_members for select to authenticated using (
  exists (select 1 from public.study_rooms r where r.id = room_id and (r.is_public or r.owner_id = auth.uid() or public.is_room_member(r.id)))
);
drop policy if exists room_members_insert_own_or_owner on public.study_room_members;
create policy room_members_insert_own_or_owner on public.study_room_members for insert to authenticated with check (
  (auth.uid() = user_id and exists (select 1 from public.study_rooms r where r.id = room_id and r.is_public))
  or public.is_room_owner(room_id)
);
drop policy if exists room_members_update_own_or_owner on public.study_room_members;
create policy room_members_update_own_or_owner on public.study_room_members for update to authenticated using (
  auth.uid() = user_id or public.is_room_owner(room_id)
) with check (auth.uid() = user_id or public.is_room_owner(room_id));
drop policy if exists room_members_delete_own_or_owner on public.study_room_members;
create policy room_members_delete_own_or_owner on public.study_room_members for delete to authenticated using (
  auth.uid() = user_id or public.is_room_owner(room_id)
);
