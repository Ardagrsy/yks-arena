-- ============================================================
-- YKS ARENA fix41 — Geri Bildirim tamamlama
-- Kullanici kendi geri bildirimlerini GOREBILIR (own select).
-- Yeni geri bildirim durumu: 'new' = İnceleniyor (UI etiketi).
-- Admin "Okundu" isaretler: status='reviewed', reviewed_at, reviewed_by.
-- Guvenlik: personel kontrolu sunucuda (is_staff_auth), silme yok.
-- ============================================================
alter table public.feedback add column if not exists reviewed_at timestamptz;
alter table public.feedback add column if not exists reviewed_by uuid references public.profiles(id);

drop policy if exists feedback_select_own on public.feedback;
create policy feedback_select_own on public.feedback for select to authenticated
  using (auth.uid() = user_id);

grant select on public.feedback to authenticated;

create or replace function public.admin_mark_feedback_read(p_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  update public.feedback
     set status = 'reviewed', reviewed_at = now(), reviewed_by = v_uid
   where id = p_id and status <> 'resolved';
  if not found then raise exception 'feedback_not_found'; end if;
  return jsonb_build_object('ok', true, 'id', p_id, 'reviewed_at', now());
end $$;
grant execute on function public.admin_mark_feedback_read(uuid) to authenticated;
