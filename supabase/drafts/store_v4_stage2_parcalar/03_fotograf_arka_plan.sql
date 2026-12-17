-- ============================================================
-- OKUMA PARÇASI (OTOMATİK ÜRETİLDİ) — ÇALIŞTIRILMAZ
-- Kaynak: supabase/migrations/20261216_store_v4_stage2.sql
-- Bu parça tek başına çalıştırılmaz; tam dosya tek transaction'da çalıştırılır.
-- ============================================================

-- ============================================================
-- 3) GÜVENLİ FOTOĞRAFLI PROFİL ARKA PLANI
-- ============================================================
-- * Görseller ÖZEL (public=false) 'profile-backgrounds' bucket'ında tutulur.
-- * Yol biçimi: <auth.uid()>/<dosya adi>; başka kullanıcının klasörüne yazma/okuma yok.
-- * Yükleme yalnızca sahibi tarafından; başkalarına gösterim yalnızca
--   status='approved' VE visibility='public' ise mümkün (RLS + signed URL).
-- * Modülasyon admin/staff tarafından; reddedilen fotoğraf aktif arka planlardan düşürülür.
-- * Onaylı fotoğrafın içeriği üzerine yazılamaz (storage UPDATE politikası yoktur);
--   değiştirmek için önce kayıt kaldırılır, eski dosya silinir, yeni dosya yeni
--   adla yüklenip yeniden moderasyona gönderilir.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('profile-backgrounds', 'profile-backgrounds', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

create table if not exists public.profile_background_photos (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  storage_path text not null,
  mime_type text,
  size_bytes bigint check (size_bytes is null or size_bytes between 1 and 5242880),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  visibility text not null default 'private' check (visibility in ('private','public')),
  reject_reason text,
  reviewed_by uuid,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profile_background_photos_path_uid check (storage_path like (user_id::text || '/%'))
);
create unique index if not exists profile_bg_photos_path_uidx on public.profile_background_photos(storage_path);
create index if not exists profile_bg_photos_user_idx on public.profile_background_photos(user_id, created_at desc);

alter table public.profile_background_photos enable row level security;
revoke all on public.profile_background_photos from public, anon;
revoke insert, update, delete on public.profile_background_photos from authenticated;
grant select on public.profile_background_photos to authenticated;
drop policy if exists pbg_select_own on public.profile_background_photos;
create policy pbg_select_own on public.profile_background_photos
  for select to authenticated using (user_id = auth.uid());
drop policy if exists pbg_select_public on public.profile_background_photos;
create policy pbg_select_public on public.profile_background_photos
  for select to authenticated using (status = 'approved' and visibility = 'public');
drop policy if exists pbg_select_staff on public.profile_background_photos;
create policy pbg_select_staff on public.profile_background_photos
  for select to authenticated using (public.is_staff_auth());

-- Aktif fotoğraf referansı (profiles'a eklenir; mevcut kolonlara dokunulmaz)
alter table public.profiles add column if not exists profile_background_photo_id uuid;
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid='public.profiles'::regclass and conname='profiles_profile_background_photo_fkey'
  ) then
    alter table public.profiles
      add constraint profiles_profile_background_photo_fkey
      foreign key (profile_background_photo_id)
      references public.profile_background_photos(id) on delete set null;
  end if;
end $$;

-- Bu kolon yalnızca aşağıdaki RPC'lerle değiştirilebilir (doğrudan istemci UPDATE'i engellenir).
create or replace function public.guard_profile_bg_photo() returns trigger
language plpgsql set search_path=public as $$
declare v_allow text;
begin
  if current_user in ('postgres','service_role','supabase_admin') then return new; end if;
  v_allow := current_setting('yks.profile_bg_rpc', true);
  if v_allow = 'on' then return new; end if;
  if new.profile_background_photo_id is distinct from old.profile_background_photo_id then
    raise exception 'profile_bg_locked';
  end if;
  return new;
end $$;
drop trigger if exists trg_guard_profile_bg on public.profiles;
create trigger trg_guard_profile_bg before update on public.profiles
  for each row execute function public.guard_profile_bg_photo();

-- Storage politikaları (storage.objects üzerinde; bucket adı sabit)
-- * UPDATE politikası BİLİNÇLİ OLARAK YOKTUR: onaylanmış bir dosyanın üzerine
--   yazılarak içeriği değiştirilemez (moderasyon atlatılamaz). Değiştirmek için
--   profile_bg_photo_remove ile kayıt kaldırılır, eski dosya silinir, yeni dosya
--   YENİ bir adla yüklenir ve profile_bg_photo_register ile yeniden incelemeye
--   gönderilir.
-- * Onaylı / görünür / aktif bir kayda ait yol üzerine INSERT veya DELETE edilemez;
--   böylece aynı yol silinip yeniden yüklenerek eski "approved" kaydı da
--   kullanılamaz.
drop policy if exists pbg_storage_update_own on storage.objects;
drop policy if exists pbg_storage_insert_own on storage.objects;
create policy pbg_storage_insert_own on storage.objects for insert to authenticated
  with check (
    bucket_id = 'profile-backgrounds'
    and (storage.foldername(name))[1] = auth.uid()::text
    and lower(name) ~ '\.(jpe?g|png|webp)$'
    and not exists (
      select 1 from public.profile_background_photos p
      where p.storage_path = name
        and (
          p.status = 'approved' or p.visibility = 'public'
          or exists (
            select 1 from public.profiles pr
            where pr.id = auth.uid() and pr.profile_background_photo_id = p.id
          )
        )
    )
  );
drop policy if exists pbg_storage_delete_own on storage.objects;
create policy pbg_storage_delete_own on storage.objects for delete to authenticated
  using (
    bucket_id = 'profile-backgrounds'
    and (storage.foldername(name))[1] = auth.uid()::text
    and not exists (
      select 1 from public.profile_background_photos p
      where p.storage_path = name
        and (
          p.status = 'approved' or p.visibility = 'public'
          or exists (
            select 1 from public.profiles pr
            where pr.id = auth.uid() and pr.profile_background_photo_id = p.id
          )
        )
    )
  );
drop policy if exists pbg_storage_select_scoped on storage.objects;
create policy pbg_storage_select_scoped on storage.objects for select to authenticated
  using (
    bucket_id = 'profile-backgrounds' and (
      (storage.foldername(name))[1] = auth.uid()::text
      or public.is_staff_auth()
      or exists (
        select 1 from public.profile_background_photos p
        where p.storage_path = name and p.status = 'approved' and p.visibility = 'public'
      )
    )
  );

drop function if exists public.profile_bg_photo_register(text, text, bigint);
create function public.profile_bg_photo_register(p_path text, p_mime text default null, p_size bigint default null)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_path text := trim(coalesce(p_path,''));
  v_mime text := lower(trim(coalesce(p_mime,'')));
  v_id uuid; v_status text; v_vis text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if v_path = '' or position('..' in v_path) > 0
     or v_path !~ ('^' || v_uid::text || '/[A-Za-z0-9][A-Za-z0-9._-]{0,119}$') then
    raise exception 'invalid_path';
  end if;
  if v_mime <> '' and v_mime not in ('image/jpeg','image/png','image/webp') then raise exception 'invalid_mime'; end if;
  if p_size is not null and (p_size <= 0 or p_size > 5242880) then raise exception 'file_too_large'; end if;
  if not exists (
    select 1 from storage.objects o
    where o.bucket_id = 'profile-backgrounds' and o.name = v_path
  ) then
    raise exception 'upload_not_found';
  end if;
  insert into public.profile_background_photos as pbg (user_id, storage_path, mime_type, size_bytes)
  values (v_uid, v_path, nullif(v_mime,''), p_size)
  on conflict (storage_path) do update
    set mime_type = coalesce(excluded.mime_type, pbg.mime_type),
        size_bytes = coalesce(excluded.size_bytes, pbg.size_bytes),
        -- Aynı yol yeniden kaydedildiğinde (örn. reddedilmiş fotoğrafın yeni
        -- içerikle tekrar gönderimi) kayıt her zaman yeniden incelemeye düşer;
        -- eski onay/red/görünürlük bilgisi taşınmaz.
        status = 'pending',
        visibility = 'private',
        reject_reason = null,
        reviewed_by = null,
        reviewed_at = null,
        updated_at = now()
    where pbg.user_id = v_uid
  returning id, status, visibility into v_id, v_status, v_vis;
  if v_id is null then raise exception 'invalid_path'; end if;
  return jsonb_build_object('ok', true, 'photo_id', v_id, 'status', v_status, 'visibility', v_vis, 'storage_path', v_path);
end $$;
revoke all on function public.profile_bg_photo_register(text, text, bigint) from public, anon;
grant execute on function public.profile_bg_photo_register(text, text, bigint) to authenticated;

drop function if exists public.profile_bg_photo_select(uuid);
create function public.profile_bg_photo_select(p_photo_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid; v_status text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  perform set_config('yks.profile_bg_rpc','on',true);
  if p_photo_id is null then
    update public.profiles set profile_background_photo_id = null where id = v_uid;
    return jsonb_build_object('ok', true, 'active_photo_id', null);
  end if;
  select user_id, status into v_owner, v_status from public.profile_background_photos where id = p_photo_id;
  if v_owner is null then raise exception 'photo_not_found'; end if;
  if v_owner <> v_uid then raise exception 'not_owned'; end if;
  if v_status = 'rejected' then raise exception 'photo_rejected'; end if;
  update public.profiles set profile_background_photo_id = p_photo_id where id = v_uid;
  return jsonb_build_object('ok', true, 'active_photo_id', p_photo_id);
end $$;
revoke all on function public.profile_bg_photo_select(uuid) from public, anon;
grant execute on function public.profile_bg_photo_select(uuid) to authenticated;

drop function if exists public.profile_bg_photo_set_visibility(uuid, text);
create function public.profile_bg_photo_set_visibility(p_photo_id uuid, p_visibility text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid; v_status text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_visibility is null or p_visibility not in ('private','public') then raise exception 'invalid_visibility'; end if;
  select user_id, status into v_owner, v_status from public.profile_background_photos where id = p_photo_id for update;
  if v_owner is null then raise exception 'photo_not_found'; end if;
  if v_owner <> v_uid then raise exception 'not_owned'; end if;
  if p_visibility = 'public' and v_status <> 'approved' then raise exception 'photo_not_approved'; end if;
  update public.profile_background_photos
    set visibility = p_visibility, updated_at = now()
    where id = p_photo_id;
  return jsonb_build_object('ok', true, 'photo_id', p_photo_id, 'visibility', p_visibility);
end $$;
revoke all on function public.profile_bg_photo_set_visibility(uuid, text) from public, anon;
grant execute on function public.profile_bg_photo_set_visibility(uuid, text) to authenticated;

drop function if exists public.profile_bg_photo_remove(uuid);
create function public.profile_bg_photo_remove(p_photo_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid; v_path text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  perform set_config('yks.profile_bg_rpc','on',true);
  select user_id, storage_path into v_owner, v_path from public.profile_background_photos where id = p_photo_id for update;
  if v_owner is null then raise exception 'photo_not_found'; end if;
  if v_owner <> v_uid then raise exception 'not_owned'; end if;
  update public.profiles set profile_background_photo_id = null
    where id = v_uid and profile_background_photo_id = p_photo_id;
  delete from public.profile_background_photos where id = p_photo_id;
  return jsonb_build_object('ok', true, 'removed', true, 'photo_id', p_photo_id, 'storage_path', v_path);
end $$;
revoke all on function public.profile_bg_photo_remove(uuid) from public, anon;
grant execute on function public.profile_bg_photo_remove(uuid) to authenticated;

drop function if exists public.profile_bg_photo_moderate(uuid, text, text);
create function public.profile_bg_photo_moderate(p_photo_id uuid, p_decision text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_owner uuid;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not (public.is_admin_auth() or public.is_staff_auth()) then raise exception 'staff_only'; end if;
  if p_decision is null or p_decision not in ('approved','rejected') then raise exception 'invalid_decision'; end if;
  select user_id into v_owner from public.profile_background_photos where id = p_photo_id for update;
  if v_owner is null then raise exception 'photo_not_found'; end if;
  perform set_config('yks.profile_bg_rpc','on',true);
  update public.profile_background_photos
    set status = p_decision,
        reject_reason = case when p_decision = 'rejected' then nullif(trim(coalesce(p_reason,'')),'') else null end,
        visibility = case when p_decision = 'rejected' then 'private' else visibility end,
        reviewed_by = auth.uid(),
        reviewed_at = now(),
        updated_at = now()
    where id = p_photo_id;
  if p_decision = 'rejected' then
    update public.profiles set profile_background_photo_id = null
      where id = v_owner and profile_background_photo_id = p_photo_id;
  end if;
  perform public.audit_log('profile_bg_moderate', v_owner,
    'photo=' || p_photo_id::text || ' decision=' || p_decision || ' ' || coalesce(p_reason,''));
  return jsonb_build_object('ok', true, 'photo_id', p_photo_id, 'status', p_decision, 'user_id', v_owner);
end $$;
revoke all on function public.profile_bg_photo_moderate(uuid, text, text) from public, anon;
grant execute on function public.profile_bg_photo_moderate(uuid, text, text) to authenticated;


