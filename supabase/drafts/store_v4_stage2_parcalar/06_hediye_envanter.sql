-- ============================================================
-- OKUMA PARÇASI (OTOMATİK ÜRETİLDİ) — ÇALIŞTIRILMAZ
-- Kaynak: supabase/migrations/20261216_store_v4_stage2.sql
-- Bu parça tek başına çalıştırılmaz; tam dosya tek transaction'da çalıştırılır.
-- ============================================================

-- ============================================================
-- 6) ADMIN ÜRÜN HEDİYE ETME + ENVANTERDEN KALDIRMA
-- ============================================================
-- * Hediye coin düşmez, sahte store_purchases satırı ÜRETMEZ; ayrı
--   store_gifts kaydı + audit_log tutulur (item_id FK'sız: ürün silinse de
--   hediye geçmişi korunur).
-- * Envanterden kaldırma yalnızca user_inventory satırını siler, kuşanılmışsa
--   equipped_cosmetics'ten düşürür; satın alma/hediye/coin geçmişine DOKUNMAZ.

create table if not exists public.store_gifts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  item_id uuid not null,
  granted_by uuid not null,
  reason text,
  created_at timestamptz not null default now()
);
create index if not exists store_gifts_user_idx on public.store_gifts(user_id, created_at desc);
create index if not exists store_gifts_item_idx on public.store_gifts(item_id);

alter table public.store_gifts enable row level security;
revoke all on public.store_gifts from public, anon;
revoke insert, update, delete on public.store_gifts from authenticated;
grant select on public.store_gifts to authenticated;
drop policy if exists store_gifts_select_own on public.store_gifts;
create policy store_gifts_select_own on public.store_gifts
  for select to authenticated using (user_id = auth.uid());
drop policy if exists store_gifts_select_staff on public.store_gifts;
create policy store_gifts_select_staff on public.store_gifts
  for select to authenticated using (public.is_staff_auth());

drop function if exists public.admin_store_gift_item(uuid, uuid, text);
create function public.admin_store_gift_item(p_user uuid, p_item uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_ins uuid;
  v_reason text := nullif(trim(coalesce(p_reason,'')),'');
  v_item_row jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_user is null or not exists(select 1 from public.profiles where id = p_user) then raise exception 'no_user'; end if;
  select to_jsonb(si) into v_item_row from public.store_items si where si.id = p_item;
  if p_item is null or v_item_row is null then raise exception 'invalid_item'; end if;

  -- Canlı user_inventory.source NOT NULL + CHECK('admin_grant','coin','iap_android','iap_ios')
  insert into public.user_inventory(user_id, item_id, source, item_snapshot)
  values (p_user, p_item, 'admin_grant', coalesce(v_item_row, '{}'::jsonb))
  on conflict (user_id, item_id) do nothing
  returning user_id into v_ins;

  if v_ins is null then
    return jsonb_build_object('ok', true, 'already', true, 'user_id', p_user, 'item_id', p_item);
  end if;

  insert into public.store_gifts(user_id, item_id, granted_by, reason)
  values (p_user, p_item, auth.uid(), v_reason);

  perform public.audit_log('store_gift_item', p_user,
    'item=' || p_item::text || ' ' || coalesce(v_reason,''));

  return jsonb_build_object('ok', true, 'already', false, 'granted', true, 'user_id', p_user, 'item_id', p_item);
end $$;
revoke all on function public.admin_store_gift_item(uuid, uuid, text) from public, anon;
grant execute on function public.admin_store_gift_item(uuid, uuid, text) to authenticated;

drop function if exists public.admin_store_remove_inventory(uuid, uuid, text);
create function public.admin_store_remove_inventory(p_user uuid, p_item uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_reason text := trim(coalesce(p_reason,''));
  v_eq jsonb; v_keys text[]; v_key text; v_val jsonb; v_uneq text := null; v_new_eq jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if v_reason = '' then raise exception 'reason_required'; end if;
  if p_user is null or not exists(select 1 from public.profiles where id = p_user) then raise exception 'no_user'; end if;
  if p_item is null then raise exception 'invalid_item'; end if;

  -- Profil önce kilitlenir; envanter silme ve equipped temizliği aynı kilit altında.
  select equipped_cosmetics into v_eq from public.profiles where id = p_user for update;
  if not found then raise exception 'no_user'; end if;

  delete from public.user_inventory where user_id = p_user and item_id = p_item;
  if not found then raise exception 'not_owned'; end if;

  if v_eq is not null and jsonb_typeof(v_eq) = 'object' then
    v_new_eq := v_eq;
    v_keys := array(select jsonb_object_keys(v_eq));
    foreach v_key in array v_keys loop
      v_val := v_eq -> v_key;
      -- Canlı biçim: {"item_id": "<uuid>", ...} nesnesi; eski düz string/sayı da eşleşir.
      if (jsonb_typeof(v_val) = 'object' and (v_val ->> 'item_id') = p_item::text)
         or (jsonb_typeof(v_val) in ('string','number') and (v_val #>> '{}') = p_item::text) then
        v_new_eq := v_new_eq - v_key;
        v_uneq := v_key;
      end if;
    end loop;
    if v_uneq is not null then
      perform set_config('yks.cosmetic_rpc','on',true);
      update public.profiles set equipped_cosmetics = v_new_eq where id = p_user;
    end if;
  end if;

  -- Satın alma, hediye, ücretsiz ödül ve coin geçmişi bilinçli olarak korunur.
  perform public.audit_log('store_remove_inventory', p_user,
    'item=' || p_item::text || ' unequipped=' || coalesce(v_uneq,'-') || ' reason=' || left(v_reason, 200));

  return jsonb_build_object('ok', true, 'removed', true, 'user_id', p_user, 'item_id', p_item, 'unequipped_slot', v_uneq);
end $$;
revoke all on function public.admin_store_remove_inventory(uuid, uuid, text) from public, anon;
grant execute on function public.admin_store_remove_inventory(uuid, uuid, text) to authenticated;


select 'store_v4_stage2 TASLAK dosyasi sonu (bu dosya calistirilmadi)' as sonuc;
