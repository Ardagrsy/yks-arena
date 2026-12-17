-- ============================================================
-- YKS ARENA — Stage 2 ÖNCESİ ESKİ TANIMLAR YEDEĞİ
-- Dosya: supabase/drafts/20261216_store_v4_stage2_eski_tanimlar_yedek.sql
--
-- BU DOSYA ÇALIŞTIRILMAK İÇİN DEĞİLDİR (SALT OKUMA YEDEĞİ).
-- Aşağıdaki tanımlar, 20261216_store_v4_stage2.sql taslağı canlıya
-- uygulanmadan önce mevcut fonksiyonların ne olduğunu kayda geçirir.
-- Hiçbir SQL bu dosya nedeniyle Supabase'de çalıştırılmadı.
--
-- İÇERİK:
--   1) admin_store_upsert_item  — CANLI GÖVDE (Supabase SQL Editor CSV'sinden birebir)
--   2) store_equip_item(uuid)   — canlı gövde ALINAMADI (aşağıda alma sorgusu + taslak v1)
--   3) store_unequip_slot(text) — canlı gövde ALINAMADI (aşağıda alma sorgusu + taslak v1)
-- ============================================================


-- ============================================================
-- 1) public.admin_store_upsert_item — CANLI GÖVDE (birebir)
-- Kaynak: pg_get_functiondef çıktısı (satır satır CSV). Yalnızca
-- girinti/boşluk düzenlendi; mantık aynen korundu.
-- NOT: Canlıdaki kategori listesi 6 değer (crown/ornament YOK).
-- ============================================================
CREATE OR REPLACE FUNCTION public.admin_store_upsert_item(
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
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
declare
  v_uid uuid := auth.uid();
  v_old public.store_items%rowtype;
  v_id uuid;
  v_slug text;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_name is null or char_length(trim(p_name)) < 2 or char_length(trim(p_name)) > 80 then raise exception 'invalid_name'; end if;
  if p_category is null or p_category not in ('frame','theme','badge','name_effect','anim_effect','collectible') then raise exception 'invalid_category'; end if;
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
      name = trim(p_name),
      description = coalesce(p_description, ''),
      category = p_category,
      rarity = p_rarity,
      image_url = nullif(trim(coalesce(p_image_url, '')), ''),
      visual_key = coalesce(nullif(trim(coalesce(p_visual_key, '')), ''), 'default'),
      preview_config = coalesce(p_preview_config, '{}'::jsonb),
      coin_enabled = coalesce(p_coin_enabled, false),
      coin_price = coalesce(p_coin_price, 0),
      iap_enabled = coalesce(p_iap_enabled, false),
      price_try = round(coalesce(p_price_try, 0)::numeric, 2),
      iap_product_id_android = nullif(trim(coalesce(p_iap_product_id_android, '')), ''),
      iap_product_id_ios = nullif(trim(coalesce(p_iap_product_id_ios, '')), ''),
      is_active = coalesce(p_is_active, true),
      is_featured = coalesce(p_is_featured, false),
      sort_order = coalesce(p_sort_order, 100),
      updated_by = v_uid,
      updated_at = now()
    where id = p_id
    returning id into v_id;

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


-- ============================================================
-- 2) public.store_equip_item(uuid) — CANLI GÖVDE ALINAMADI
-- ------------------------------------------------------------
-- Ekran görüntülerinde yalnızca imza göründü:
--   store_equip_item(uuid)
-- Canlı gövde bu yedeğe yazılmadı (tahmin edilmedi).
-- Canlıya dokunmadan önce SQL Editor'da şu SALT OKUMA sorgusu ile
-- gerçek gövdeyi alıp bu dosyaya ekleyin:
--
--   select pg_get_functiondef(p.oid)
--   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--   where n.nspname = 'public' and p.proname = 'store_equip_item';
--
-- Aşağıdaki tanım CANLI DEĞİLDİR; Stage 2 taslağının v1 (düzeltme öncesi)
-- halidir ve yalnızca kayıt amaçlı saklanmıştır.
-- ============================================================
-- [TASLAK v1 — canlı değil]
-- create function public.store_equip_item(p_item_id uuid)
-- returns jsonb language plpgsql security definer set search_path=public as $$
-- declare
--   v_uid uuid := auth.uid();
--   v_cat text; v_active boolean; v_eq jsonb; v_owned boolean;
-- begin
--   if v_uid is null then raise exception 'auth_required'; end if;
--   if p_item_id is null then raise exception 'invalid_item'; end if;
--   select category, is_active into v_cat, v_active from public.store_items where id = p_item_id;
--   if v_cat is null then raise exception 'invalid_item'; end if;
--   if not (v_cat = any(public.store_slot_list())) then raise exception 'invalid_category'; end if;
--   select exists(select 1 from public.user_inventory where user_id = v_uid and item_id = p_item_id) into v_owned;
--   if not v_owned then raise exception 'not_owned'; end if;
--   select equipped_cosmetics into v_eq from public.profiles where id = v_uid for update;
--   if v_eq is null or jsonb_typeof(v_eq) <> 'object' then v_eq := '{}'::jsonb; end if;
--   v_eq := jsonb_set(v_eq, array[v_cat], to_jsonb(p_item_id::text), true);
--   update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
--   return jsonb_build_object('ok', true, 'equipped', v_eq);
-- end $$;


-- ============================================================
-- 3) public.store_unequip_slot(text) — CANLI GÖVDE ALINAMADI
-- ------------------------------------------------------------
-- Ekran görüntülerinde yalnızca imza göründü:
--   store_unequip_slot(text)
-- Canlı gövde bu yedeğe yazılmadı (tahmin edilmedi).
-- Canlıya dokunmadan önce şu SALT OKUMA sorgusu ile alın:
--
--   select pg_get_functiondef(p.oid)
--   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--   where n.nspname = 'public' and p.proname = 'store_unequip_slot';
--
-- Aşağıdaki tanım CANLI DEĞİLDİR; Stage 2 taslağının v1 hali.
-- ============================================================
-- [TASLAK v1 — canlı değil]
-- create function public.store_unequip_slot(p_slot text)
-- returns jsonb language plpgsql security definer set search_path=public as $$
-- declare
--   v_uid uuid := auth.uid();
--   v_eq jsonb;
-- begin
--   if v_uid is null then raise exception 'auth_required'; end if;
--   if p_slot is null or not (p_slot = any(public.store_slot_list())) then raise exception 'invalid_slot'; end if;
--   select equipped_cosmetics into v_eq from public.profiles where id = v_uid for update;
--   if v_eq is null or jsonb_typeof(v_eq) <> 'object' then v_eq := '{}'::jsonb; end if;
--   v_eq := v_eq - p_slot;
--   update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
--   return jsonb_build_object('ok', true, 'equipped', v_eq);
-- end $$;


-- ============================================================
-- 4) BEKLEYEN CANLI TANIMLAR — store_equip_item(uuid)
-- ------------------------------------------------------------
-- DURUM: Canlı tanım HENÜZ ALINMADI (bu çalışma alanında Supabase
-- bağlantısı yok; SQL çalıştırılmadı). Aşağıdaki sorgu Supabase SQL
-- Editor'da SALT OKUMA olarak çalıştırılıp sonucu CSV olarak
-- paylaşıldığında canlı tanım bu başlığın altına eklenecektir.
-- Bu bölüm silinmeyecek/değiştirilmeyecek; yalnızca altına ekleme yapılır.
--
--   select pg_get_functiondef(p.oid) as tanim
--   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--   where n.nspname = 'public' and p.proname = 'store_equip_item';
-- ============================================================


-- ============================================================
-- 5) BEKLEYEN CANLI TANIMLAR — store_unequip_slot(text)
-- ------------------------------------------------------------
-- DURUM: Canlı tanım HENÜZ ALINMADI (yukarıdaki 4. bölümle aynı).
-- Sorgu (SALT OKUMA):
--
--   select pg_get_functiondef(p.oid) as tanim
--   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--   where n.nspname = 'public' and p.proname = 'store_unequip_slot';
-- ============================================================


-- ============================================================
-- 6) BEKLEYEN CANLI DOĞRULAMA — store_price_history tablosu
-- ------------------------------------------------------------
-- DURUM: Tablo varlığı/kolonları/kısıtları HENÜZ DOĞRULANMADI.
-- admin_store_upsert_item canlı gövdesi bu tabloya insert yaptığı için
-- güçlü şekilde mevcut kabul edildi; ancak Supabase'den teyit alınmadı.
-- Taslak ön kontrolü (0.1) tablo yoksa migration'ı baştan durdurur.
-- Sorgular (SALT OKUMA):
--
--   select column_name, data_type, is_nullable, column_default
--   from information_schema.columns
--   where table_schema = 'public' and table_name = 'store_price_history'
--   order by ordinal_position;
--
--   select conname, pg_get_constraintdef(oid) as tanim
--   from pg_constraint
--   where conrelid = 'public.store_price_history'::regclass;
--
--   select indexname, indexdef from pg_indexes
--   where schemaname = 'public' and tablename = 'store_price_history';
-- ============================================================


-- ============================================================
-- 7) CANLI TANIM (2026-12-17 CSV ile alındı) — public.store_equip_item(uuid)
-- Kaynak: pg_get_functiondef çıktısı. Yalnızca girinti düzenlendi; mantık aynen.
-- ============================================================
CREATE OR REPLACE FUNCTION public.store_equip_item(p_item_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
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
  v_eq := coalesce(v_eq, '{}'::jsonb) || jsonb_build_object(v_cat, v_payload);

  perform set_config('yks.cosmetic_rpc', 'on', true);
  update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
  perform set_config('yks.cosmetic_rpc', 'off', true);
  return v_eq;
end $function$;


-- ============================================================
-- 8) CANLI TANIM (2026-12-17 CSV ile alındı) — public.store_unequip_slot(text)
-- Kaynak: pg_get_functiondef çıktısı. Yalnızca girinti düzenlendi.
-- NOT: Canlı yuva listesi 6 değer (crown/ornament YOK).
-- ============================================================
CREATE OR REPLACE FUNCTION public.store_unequip_slot(p_slot text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
declare v_uid uuid := auth.uid(); v_eq jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_slot is null or p_slot not in ('frame','theme','badge','name_effect','anim_effect','collectible') then
    raise exception 'invalid_slot';
  end if;
  select coalesce(equipped_cosmetics, '{}'::jsonb) into v_eq from public.profiles where id = v_uid for update;
  if not found then raise exception 'no_user'; end if;
  v_eq := coalesce(v_eq, '{}'::jsonb) - p_slot;
  perform set_config('yks.cosmetic_rpc', 'on', true);
  update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
  perform set_config('yks.cosmetic_rpc', 'off', true);
  return v_eq;
end $function$;


-- ============================================================
-- 9) DOĞRULANDI (2026-12-17 CSV) — public.store_price_history
-- Kolonlar: id, item_id (NOT NULL, FK -> store_items ON DELETE CASCADE),
-- actor_id (FK -> profiles ON DELETE SET NULL), old_coin_enabled, new_coin_enabled,
-- old_coin_price, new_coin_price, old_iap_enabled, new_iap_enabled,
-- old_price_try, new_price_try, reason, created_at (NOT NULL DEFAULT now()).
-- Kısıtlar: store_price_history_pkey, store_price_history_item_id_fkey,
-- store_price_history_actor_id_fkey. CHECK kısıtı YOK; indeks sorgusu CSV'de yok.
-- admin_store_upsert_item insert kolonlarıyla birebir uyumlu.
-- ============================================================


-- ============================================================
-- 10) DOĞRULANDI (2026-12-17 CSV) — store_price_history indeksleri
--   store_price_history_pkey : UNIQUE btree (id)
--   idx_store_price_history_item : btree (item_id, created_at DESC)
-- (9. bölümdeki "indeks sorgusu CSV'de yok" notu bu bölümle tamamlanmıştır.)
-- ============================================================
