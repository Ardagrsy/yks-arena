-- ============================================================
-- YKS ARENA fix37 — Geri Bildirim sistemi
-- Tablo: feedback (kullanici, kullanici adi, kategori, mesaj, durum, tarih)
-- Guvenlik: kullanici sadece kendi geri bildirimini EKLEYEBILIR (RPC uzerinden,
-- user_id/kullanici adi sunucuda auth+profiles'tan alinir, istemci uyduramaz).
-- Okuma/guncelleme yalnizca staff (admin/mod). Silme politikasi YOK.
-- ============================================================
create table if not exists public.feedback(
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  username text not null default '',
  category text not null check (category in ('Öneri','Hata Bildirimi','Şikâyet','Diğer')),
  message text not null check (char_length(btrim(message)) between 10 and 4000),
  status text not null default 'new' check (status in ('new','reviewed','resolved')),
  created_at timestamptz not null default now()
);
alter table public.feedback enable row level security;

drop policy if exists feedback_insert_own on public.feedback;
create policy feedback_insert_own on public.feedback for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists feedback_select_staff on public.feedback;
create policy feedback_select_staff on public.feedback for select to authenticated
  using (public.is_staff_auth());

drop policy if exists feedback_update_staff on public.feedback;
create policy feedback_update_staff on public.feedback for update to authenticated
  using (public.is_staff_auth()) with check (public.is_staff_auth());

grant select, insert, update on public.feedback to authenticated;

create or replace function public.submit_feedback(p_category text, p_message text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_user text := ''; v_msg text := btrim(coalesce(p_message,''));
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_category not in ('Öneri','Hata Bildirimi','Şikâyet','Diğer') then raise exception 'invalid_category'; end if;
  if char_length(v_msg) < 10 then raise exception 'message_too_short'; end if;
  if char_length(v_msg) > 4000 then raise exception 'message_too_long'; end if;
  select coalesce(username,'') into v_user from public.profiles where id = v_uid;
  insert into public.feedback(user_id, username, category, message, status)
    values(v_uid, coalesce(v_user,''), p_category, v_msg, 'new');
  return jsonb_build_object('ok', true, 'created_at', now());
end $$;
grant execute on function public.submit_feedback(text,text) to authenticated;
