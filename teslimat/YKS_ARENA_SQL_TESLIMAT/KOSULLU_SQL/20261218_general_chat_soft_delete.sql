-- ============================================================
-- YKS ARENA — GENEL SOHBET: YUMUŞAK SİLME + SİLEN ROLÜ + YETKİ SERTLEŞTİRME
-- Dosya: supabase/migrations/20261218_general_chat_soft_delete.sql
-- Ön koşul: 20261217_general_chat.sql uygulanmış olmalı (canlıda uygulandı).
--
-- AMAÇ
--   * Moderatör/admin bir mesajı sildiğinde satır silinmez; "silindi" olarak
--     işaretlenir: deleted_at, deleted_by, deleted_by_role ('admin'|'moderator'|'user').
--   * Silenin rolü İSTEMCİDEN DEĞİL, sunucuda profiles.role'den belirlenir.
--     Böylece arayüzde yanlış admin/moderatör etiketi oluşamaz.
--   * Silinen mesajın içeriği temizlenir (content='') ve general_chat_list
--     yalnız 'silindi' bilgisini + silen rolünü döndürür.
--   * Normal kullanıcı başkasının mesajını silemez: hem RPC'de (not_allowed) hem
--     tablo yetkilerinde (authenticated için INSERT/UPDATE/DELETE geri alınır) hem
--     de BEFORE UPDATE tetikleyicisinde zorunlu kılınır.
--   * Mesaj SAHİBİ kendi mesajını silebilir (rol 'user' -> "Kullanıcı tarafından silindi.").
--   * admin_delete_message 'general' türü de yumuşak siler; dm/clan/room aynen korunur.
--
-- DOKUNULMAYANLAR
--   * Mevcut mesajlar/geçmiş korunur (yalnız yeni kolonlar eklenir; eski satırlar
--     deleted_at = null ile aynen geçerli mesaj kalır).
--   * Mağaza, coin, envanter, kuşanma, diğer sohbet tabloları ve mevcut audit_log
--     kayıtlarına dokunulmaz.
--
-- IDEMPOTENT: Tekrar çalıştırılabilir.
--
-- GERİ DÖNÜŞ (ROLLBACK) NOTU
--   * Bu migration'ın eklediği kolonlar eski istemciyle uyumludur (yok sayılır).
--   * Tam geri dönüş istenirse:
--     drop trigger if exists trg_guard_general_chat_delete on public.general_chat_messages;
--     drop function if exists public.guard_general_chat_delete();
--     -- sonra 20261217_general_chat.sql içindeki general_chat_list / general_chat_delete /
--     -- admin_delete_message tanımları tekrar çalıştırılabilir (kolonlar kalabilir).
-- ============================================================

-- ============================================================
-- 1) YENİ KOLONLAR + İÇERİK CHECK'İ (silinmiş satırda content boş olabilir)
-- ============================================================
alter table public.general_chat_messages
  add column if not exists deleted_at timestamptz;
alter table public.general_chat_messages
  add column if not exists deleted_by uuid references public.profiles(id) on delete set null;
alter table public.general_chat_messages
  add column if not exists deleted_by_role text;

do $$
declare
  v_con text;
begin
  select conname into v_con
    from pg_constraint
   where conrelid = 'public.general_chat_messages'::regclass
     and contype = 'c'
     and pg_get_constraintdef(oid) ilike '%char_length%'
   limit 1;
  if v_con is not null then
    execute format('alter table public.general_chat_messages drop constraint %I', v_con);
  end if;
  alter table public.general_chat_messages
    add constraint general_chat_messages_content_check
    check ((deleted_at is not null) or (char_length(content) between 1 and 500));
  alter table public.general_chat_messages
    drop constraint if exists general_chat_deleted_role_check;
  alter table public.general_chat_messages
    add constraint general_chat_deleted_role_check
    check (deleted_by_role is null or deleted_by_role in ('admin','moderator','user'));
end $$;

-- Hızlı liste sorgusu için silinme alanı indeksi (küçük tablo; ek yük ihmal edilebilir).
create index if not exists general_chat_messages_deleted_idx
  on public.general_chat_messages(deleted_at) where deleted_at is not null;

-- ============================================================
-- 2) TABLO YETKİLERİ: girişli kullanıcı yalnız SELECT; yazma sadece RPC ile
-- ============================================================
revoke insert, update, delete, truncate, references, trigger on public.general_chat_messages from public;
revoke insert, update, delete, truncate, references, trigger on public.general_chat_messages from anon;
revoke insert, update, delete, truncate, references, trigger on public.general_chat_messages from authenticated;
grant select on public.general_chat_messages to authenticated;

-- ============================================================
-- 3) VERİTABANI TETİKLEYİCİSİ: silmeyi ve silenin rolünü zorunlu kılar
--    * Yalnız "silindi" işaretlemesine izin verir; içerik/başka alan değiştirilemez.
--    * Başkasının mesajını yalnız admin/moderatör işaretleyebilir.
--    * deleted_by / deleted_by_role her zaman auth.uid() ve profiles.role'den yazılır.
-- ============================================================
create or replace function public.guard_general_chat_delete()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_role text;
begin
  if new.id is distinct from old.id
     or new.sender_id is distinct from old.sender_id
     or new.created_at is distinct from old.created_at then
    raise exception 'not_allowed';
  end if;
  if old.deleted_at is not null then
    raise exception 'not_allowed';
  end if;
  if new.deleted_at is null then
    if new is distinct from old then raise exception 'not_allowed'; end if;
    return new;
  end if;

  if v_uid is null then raise exception 'auth_required'; end if;
  select role into v_role from public.profiles where id = v_uid;
  v_role := case when v_role in ('admin','moderator') then v_role else 'user' end;
  if old.sender_id <> v_uid and v_role = 'user' then
    raise exception 'not_allowed';
  end if;

  new.deleted_at := now();
  new.deleted_by := v_uid;
  new.deleted_by_role := v_role;
  new.content := '';
  return new;
end $$;

drop trigger if exists trg_guard_general_chat_delete on public.general_chat_messages;
create trigger trg_guard_general_chat_delete
  before update on public.general_chat_messages
  for each row execute function public.guard_general_chat_delete();

-- ============================================================
-- 4) general_chat_list: silinme bilgisi + silenin rolü/adı; silinmiş içerik gizli
-- ============================================================
create or replace function public.general_chat_list(p_limit int default 100)
returns jsonb
language plpgsql
security definer
stable
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_limit int := greatest(1, least(coalesce(p_limit, 100), 200));
  v jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select coalesce(jsonb_agg(x order by x.created_at asc), '[]'::jsonb) into v
    from (
      select m.id, m.sender_id,
             case when m.deleted_at is null then m.content else '' end as content,
             m.created_at,
             m.deleted_at, m.deleted_by, m.deleted_by_role,
             case when m.deleted_at is null then null
                  else coalesce(dp.display_name, dp.username, '') end as deleted_by_name,
             coalesce(p.display_name, p.username, 'Oyuncu') as display_name,
             p.username, p.avatar_url, p.role, p.equipped_cosmetics
        from public.general_chat_messages m
        left join public.profiles p on p.id = m.sender_id
        left join public.profiles dp on dp.id = m.deleted_by
       order by m.created_at desc
       limit v_limit
    ) x;
  return coalesce(v, '[]'::jsonb);
end $$;

revoke all on function public.general_chat_list(int) from public;
revoke all on function public.general_chat_list(int) from anon;
grant execute on function public.general_chat_list(int) to authenticated;

-- ============================================================
-- 5) general_chat_delete: yumuşak silme; sahip veya staff; rol sunucuda belirlenir
-- ============================================================
create or replace function public.general_chat_delete(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_owner uuid;
  v_deleted_at timestamptz;
  v_role text;
  v_stored_role text;
  v_at timestamptz;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select sender_id, deleted_at, deleted_by_role
    into v_owner, v_deleted_at, v_stored_role
    from public.general_chat_messages
   where id = p_id
   for update;
  if v_owner is null then
    return jsonb_build_object('deleted', false, 'reason', 'not_found');
  end if;
  if v_deleted_at is not null then
    return jsonb_build_object('deleted', true, 'already', true, 'id', p_id,
      'sender_id', v_owner, 'deleted_at', v_deleted_at,
      'deleted_by_role', coalesce(v_stored_role, 'user'));
  end if;

  select role into v_role from public.profiles where id = v_uid;
  v_role := case when v_role in ('admin','moderator') then v_role else 'user' end;
  if v_owner <> v_uid and v_role = 'user' then
    raise exception 'not_allowed';
  end if;

  update public.general_chat_messages
     set deleted_at = now(), deleted_by = v_uid, deleted_by_role = v_role, content = ''
   where id = p_id
  returning deleted_at into v_at;

  if v_owner <> v_uid then
    perform public.audit_log('delete_message', p_id, 'general');
  end if;
  return jsonb_build_object('deleted', true, 'id', p_id, 'sender_id', v_owner,
    'deleted_at', v_at, 'deleted_by_role', v_role);
end $$;

revoke all on function public.general_chat_delete(uuid) from public;
revoke all on function public.general_chat_delete(uuid) from anon;
grant execute on function public.general_chat_delete(uuid) to authenticated;

-- ============================================================
-- 6) Yönetim: admin_delete_message — dm/clan/room aynen; 'general' yumuşak siler
-- ============================================================
create or replace function public.admin_delete_message(p_kind text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text;
begin
  if not public.is_staff_auth() then raise exception 'staff_only'; end if;
  if p_kind = 'dm' then delete from public.direct_messages where id = p_id;
  elsif p_kind = 'clan' then delete from public.clan_messages where id = p_id;
  elsif p_kind = 'room' then delete from public.study_room_messages where id = p_id;
  elsif p_kind = 'general' then
    select role into v_role from public.profiles where id = auth.uid();
    update public.general_chat_messages
       set deleted_at = now(), deleted_by = auth.uid(),
           deleted_by_role = case when v_role in ('admin','moderator') then v_role else 'user' end,
           content = ''
     where id = p_id and deleted_at is null;
  else raise exception 'invalid_kind'; end if;
  perform public.audit_log('delete_message', p_id, p_kind);
end $$;

revoke all on function public.admin_delete_message(text, uuid) from public;
revoke all on function public.admin_delete_message(text, uuid) from anon;
grant execute on function public.admin_delete_message(text, uuid) to authenticated;
