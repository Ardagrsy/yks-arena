-- ============================================================
-- YKS ARENA fix43 — Geri bildirime YÖNETİCİ CEVABI
-- admin_reply: yoneticinin cevabi (kullanici kendi ekraninda gorur)
-- admin_reply_feedback: staff-only RPC, cevabi yazar + durumu 'reviewed' yapar.
-- ============================================================
alter table public.feedback add column if not exists admin_reply text;
alter table public.feedback add column if not exists replied_at timestamptz;
alter table public.feedback add column if not exists replied_by uuid references public.profiles(id);

create or replace function public.admin_reply_feedback(p_id uuid, p_reply text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_reply text := btrim(coalesce(p_reply,''));
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  if char_length(v_reply) < 1 then raise exception 'reply_empty'; end if;
  if char_length(v_reply) > 2000 then raise exception 'reply_too_long'; end if;
  update public.feedback
     set admin_reply = v_reply, replied_at = now(), replied_by = v_uid, status = 'reviewed'
   where id = p_id;
  if not found then raise exception 'feedback_not_found'; end if;
  return jsonb_build_object('ok', true, 'id', p_id, 'replied_at', now());
end $$;
grant execute on function public.admin_reply_feedback(uuid,text) to authenticated;
