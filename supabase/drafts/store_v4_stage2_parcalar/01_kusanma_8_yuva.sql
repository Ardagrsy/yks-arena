-- ============================================================
-- OKUMA PARÇASI (OTOMATİK ÜRETİLDİ) — ÇALIŞTIRILMAZ
-- Kaynak: supabase/migrations/20261216_store_v4_stage2.sql
-- Bu parça tek başına çalıştırılmaz; tam dosya tek transaction'da çalıştırılır.
-- ============================================================

-- ============================================================
-- 1) crown / ornament KALICI KUŞANMA (8 yuva)
-- ============================================================
-- Tablo/kolon değişikliği YOK. Yalnızca store_items_category_check kısıtı
-- 8 yuvayı kapsayacak şekilde yenilenir, kuşanma RPC'leri 8 yuva ile
-- yeniden tanımlanır ve admin_store_upsert_item yeni yuvaları kabul edecek
-- şekilde güncellenir.
--
-- equipped_cosmetics canlı biçimi (Supabase'den doğrulandı):
--   { "<yuva>": { "name": "...", "rarity": "...", "item_id": "<uuid>" } }
-- (eski düz string değerler de okunabilir kalır; hiçbir değer {}'a sıfırlanmaz)
-- Güncelleme yalnızca yks.cosmetic_rpc='on' iken guard_equipped_cosmetics'i geçer.

create or replace function public.store_slot_list()
returns text[] language sql immutable set search_path=public as $$
  select array['frame','crown','theme','badge','name_effect','anim_effect','ornament','collectible']::text[];
$$;
revoke all on function public.store_slot_list() from public, anon, authenticated;

-- Yalnızca bilinen kısıt adı düşürülür (başka CHECK'lere dokunulmaz).
alter table public.store_items drop constraint if exists store_items_category_check;
alter table public.store_items
  add constraint store_items_category_check
  check (category in ('frame','crown','theme','badge','name_effect','anim_effect','ornament','collectible'));

-- Eski (canlı) tanımlar: supabase/drafts/20261216_store_v4_stage2_eski_tanimlar_yedek.sql
-- Canlı tanımlar 2026-12-17'de pg_get_functiondef ile alındı.
--
-- store_equip_item: canlı gövde BİREBİR korunur (payload 7 alan, dönüş v_eq,
-- yks.cosmetic_rpc on/off). Kategori kısıtı canlıda yok; eklenmedi.
-- Tek fark: guard'ın beklediği GUC zaten canlıda set ediliyor, davranış aynı.
drop function if exists public.store_equip_item(uuid);
create function public.store_equip_item(p_item_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_inv public.user_inventory%rowtype;
  v_item public.store_items%rowtype;
  v_cat text; v_payload jsonb; v_eq jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_item_id is null then raise exception 'invalid_item'; end if;
  select * into v_inv from public.user_inventory where user_id = v_uid and item_id = p_item_id;
  if not found then raise exception 'not_owned'; end if;

  select * into v_item from public.store_items where id = p_item_id;
  v_cat := coalesce(v_item.category, v_inv.item_snapshot->>'category', 'collectible');

  v_payload := jsonb_build_object(
    'item_id', p_item_id,
    'name', coalesce(v_item.name, v_inv.item_snapshot->>'name'),
    'category', v_cat,
    'rarity', coalesce(v_item.rarity, v_inv.item_snapshot->>'rarity', 'normal'),
    'visual_key', coalesce(v_item.visual_key, v_inv.item_snapshot->>'visual_key', 'default'),
    'image_url', coalesce(v_item.image_url, v_inv.item_snapshot->>'image_url'),
    'preview_config', coalesce(v_item.preview_config, v_inv.item_snapshot->'preview_config', '{}'::jsonb)
  );

  select coalesce(equipped_cosmetics, '{}'::jsonb) into v_eq from public.profiles where id = v_uid for update;
  if not found then raise exception 'no_user'; end if;
  -- Canlı biçim: {"<yuva>": {"item_id","name","category","rarity","visual_key","image_url","preview_config"}}
  -- Canlı gövdedeki gibi || birleştirmesi kullanılır (diğer yuvalar korunur).
  v_eq := coalesce(v_eq, '{}'::jsonb) || jsonb_build_object(v_cat, v_payload);

  perform set_config('yks.cosmetic_rpc', 'on', true);
  update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
  perform set_config('yks.cosmetic_rpc', 'off', true);
  return v_eq;
end $$;
revoke all on function public.store_equip_item(uuid) from public, anon;
grant execute on function public.store_equip_item(uuid) to authenticated;

-- store_unequip_slot: canlı gövde korunur; TEK fark yuva listesi.
-- Canlı liste 6 değer (frame,theme,badge,name_effect,anim_effect,collectible);
-- yeni yuvalar crown/ornament için store_slot_list() (8 değer) kullanılır.
drop function if exists public.store_unequip_slot(text);
create function public.store_unequip_slot(p_slot text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_uid uuid := auth.uid(); v_eq jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_slot is null or not (p_slot = any(public.store_slot_list())) then
    raise exception 'invalid_slot';
  end if;
  select coalesce(equipped_cosmetics, '{}'::jsonb) into v_eq from public.profiles where id = v_uid for update;
  if not found then raise exception 'no_user'; end if;
  v_eq := coalesce(v_eq, '{}'::jsonb) - p_slot;
  perform set_config('yks.cosmetic_rpc', 'on', true);
  update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
  perform set_config('yks.cosmetic_rpc', 'off', true);
  return v_eq;
end $$;
revoke all on function public.store_unequip_slot(text) from public, anon;
grant execute on function public.store_unequip_slot(text) to authenticated;

-- 1b) admin_store_upsert_item: canlı gövde (2026-12-17 CSV) aynen korunarak
-- yalnız kategori beyaz listesi 8 yuvaya genişletilir. Canlıdaki eski tanım
-- supabase/drafts/20261216_store_v4_stage2_eski_tanimlar_yedek.sql içinde.
-- create or replace kullanılır (drop yok): mevcut yetkiler/bağımlılıklar korunur.
create or replace function public.admin_store_upsert_item(
  p_id uuid DEFAULT NULL::uuid,
  p_name text DEFAULT NULL::text,
  p_description text DEFAULT ''::text,
  p_category text DEFAULT 'frame'::text,
  p_rarity text DEFAULT 'normal'::text,
  p_image_url text DEFAULT NULL::text,
  p_visual_key text DEFAULT 'default'::text,
  p_preview_config jsonb DEFAULT '{}'::jsonb,
  p_coin_enabled boolean DEFAULT true,
  p_coin_price bigint DEFAULT 0,
  p_iap_enabled boolean DEFAULT false,
  p_price_try numeric DEFAULT 0,
  p_iap_product_id_android text DEFAULT NULL::text,
  p_iap_product_id_ios text DEFAULT NULL::text,
  p_is_active boolean DEFAULT true,
  p_is_featured boolean DEFAULT false,
  p_sort_order integer DEFAULT 100
)
returns jsonb language plpgsql security definer set search_path=public as $function$
declare
  v_uid uuid := auth.uid();
  v_old public.store_items%rowtype;
  v_id uuid;
  v_slug text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_name is null or char_length(trim(p_name)) < 2 or char_length(trim(p_name)) > 80 then raise exception 'invalid_name'; end if;
  if p_category is null or p_category not in ('frame','crown','theme','badge','name_effect','anim_effect','ornament','collectible') then raise exception 'invalid_category'; end if;
  if p_rarity is null or p_rarity not in ('normal','rare','epic','legendary') then raise exception 'invalid_rarity'; end if;
  if nullif(trim(coalesce(p_image_url, '')), '') is not null and trim(p_image_url) !~* '^https?://' then raise exception 'invalid_image_url'; end if;
  if coalesce(p_coin_price, 0) < 0 or coalesce(p_price_try, 0) < 0 then raise exception 'invalid_price'; end if;
  if not coalesce(p_coin_enabled, false) and not coalesce(p_iap_enabled, false) then raise exception 'at_least_one_payment_method'; end if;
  if coalesce(p_coin_enabled, false) and coalesce(p_coin_price, 0) <= 0 then raise exception 'coin_price_must_be_positive'; end if;
  if coalesce(p_iap_enabled, false) and coalesce(p_price_try, 0) <= 0 then raise exception 'try_price_must_be_positive'; end if;
  if coalesce(p_iap_enabled, false)
     and nullif(trim(coalesce(p_iap_product_id_android, '')), '') is null
     and nullif(trim(coalesce(p_iap_product_id_ios, '')), '') is null then
    raise exception 'iap_sku_required';
  end if;

  if p_id is not null then
    select * into v_old from public.store_items where id = p_id;
    if not found then raise exception 'item_not_found'; end if;

    update public.store_items set
      name = trim(p_name), description = coalesce(p_description, ''),
      category = p_category, rarity = p_rarity,
      image_url = nullif(trim(coalesce(p_image_url, '')), ''),
      visual_key = coalesce(nullif(trim(coalesce(p_visual_key, '')), ''), 'default'),
      preview_config = coalesce(p_preview_config, '{}'::jsonb),
      coin_enabled = coalesce(p_coin_enabled, false), coin_price = coalesce(p_coin_price, 0),
      iap_enabled = coalesce(p_iap_enabled, false),
      price_try = round(coalesce(p_price_try, 0)::numeric, 2),
      iap_product_id_android = nullif(trim(coalesce(p_iap_product_id_android, '')), ''),
      iap_product_id_ios = nullif(trim(coalesce(p_iap_product_id_ios, '')), ''),
      is_active = coalesce(p_is_active, true),
      is_featured = coalesce(p_is_featured, false),
      sort_order = coalesce(p_sort_order, 100),
      updated_by = v_uid, updated_at = now()
    where id = p_id returning id into v_id;

    if v_old.coin_enabled is distinct from coalesce(p_coin_enabled, false)
       or v_old.coin_price is distinct from coalesce(p_coin_price, 0)
       or v_old.iap_enabled is distinct from coalesce(p_iap_enabled, false)
       or v_old.price_try is distinct from round(coalesce(p_price_try, 0)::numeric, 2) then
      insert into public.store_price_history(
        item_id, actor_id, old_coin_enabled, new_coin_enabled,
        old_coin_price, new_coin_price, old_iap_enabled, new_iap_enabled,
        old_price_try, new_price_try, reason
      ) values (
        v_id, v_uid, v_old.coin_enabled, coalesce(p_coin_enabled, false),
        v_old.coin_price, coalesce(p_coin_price, 0),
        v_old.iap_enabled, coalesce(p_iap_enabled, false),
        v_old.price_try, round(coalesce(p_price_try, 0)::numeric, 2), 'Ürün düzenleme'
      );
    end if;
    perform public.audit_log('store_edit_item', v_id, 'name=' || trim(p_name) || ' coin=' || coalesce(p_coin_price,0) || ' try=' || round(coalesce(p_price_try,0)::numeric,2));
  else
    v_slug := regexp_replace(lower(trim(p_name)), '[^a-z0-9]+', '_', 'g') || '_' || substr(replace(gen_random_uuid()::text,'-',''),1,6);
    insert into public.store_items(
      slug, name, description, category, rarity, image_url, visual_key, preview_config,
      coin_enabled, coin_price, iap_enabled, price_try,
      iap_product_id_android, iap_product_id_ios,
      is_active, is_featured, sort_order, created_by, updated_by
    ) values (
      v_slug, trim(p_name), coalesce(p_description, ''), p_category, p_rarity,
      nullif(trim(coalesce(p_image_url, '')), ''),
      coalesce(nullif(trim(coalesce(p_visual_key, '')), ''), 'default'),
      coalesce(p_preview_config, '{}'::jsonb),
      coalesce(p_coin_enabled, false), coalesce(p_coin_price, 0),
      coalesce(p_iap_enabled, false), round(coalesce(p_price_try, 0)::numeric, 2),
      nullif(trim(coalesce(p_iap_product_id_android, '')), ''),
      nullif(trim(coalesce(p_iap_product_id_ios, '')), ''),
      coalesce(p_is_active, true), coalesce(p_is_featured, false),
      coalesce(p_sort_order, 100), v_uid, v_uid
    ) returning id into v_id;
    perform public.audit_log('store_create_item', v_id, 'name=' || trim(p_name) || ' coin=' || coalesce(p_coin_price,0) || ' try=' || round(coalesce(p_price_try,0)::numeric,2));
  end if;

  return jsonb_build_object('ok', true, 'id', v_id);
end $function$;
revoke all on function public.admin_store_upsert_item(uuid,text,text,text,text,text,text,jsonb,boolean,bigint,boolean,numeric,text,text,boolean,boolean,integer) from public, anon;
grant execute on function public.admin_store_upsert_item(uuid,text,text,text,text,text,text,jsonb,boolean,bigint,boolean,numeric,text,text,boolean,boolean,integer) to authenticated;

-- NOT: Canlıdan doğrulandı: store_buy_with_coin ve store_catalog_list gövdelerinde
-- kategori beyaz listesi YOK; yeni yuvalar (crown, ornament) bu iki fonksiyonda
-- engellenmez. Bu yüzden o fonksiyonlara dokunulmaz.


