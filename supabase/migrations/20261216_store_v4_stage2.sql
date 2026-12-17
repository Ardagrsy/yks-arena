-- ============================================================
-- YKS ARENA — Mağaza v4 AŞAMA 2 TASLAĞI (ÇALIŞTIRILMADI / ONAY BEKLİYOR)
-- Dosya: supabase/migrations/20261216_store_v4_stage2.sql
--
-- ÖNEMLİ:
--   * Bu dosya yalnızca TASLAKTIR; hiçbir Supabase ortamında çalıştırılmadı.
--   * Kurulu 7 parçalık YKS_ARENA_STORE_FINAL.sql çalışma alanında bulunamadı.
--     Bu yüzden mevcut store_* tablolarının/RPC'lerinin kesin gövdesi ve
--     kısıt adları BİLİNMİYOR. Taslak; çalışma alanındaki diğer migration'lar
--     (coin_transactions, admin_audit_log, guard_profile_sensitive,
--     admin_coin_adjust, is_admin_auth/is_staff_auth, app_config, study_sessions)
--     ve index.html'deki mağaza istemci sözleşmeleri esas alınarak hazırlandı.
--   * Dosya başındaki "0) ÖN KONTROL" bloğu; beklenen tablo/kolon/fonksiyon/
--     tekil indeks yoksa veya bilinmeyen kategori/status değeri varsa migration'ı
--     DAHA İLK ADIMDA HATA İLE DURDURUR (hiçbir değişiklik uygulanmaz).
--   * Tüm bölümler idempotenttir: tekrar çalıştırılabilir; mevcut coin, envanter,
--     satın alma geçmişi, profil ve audit verisini SİLMEZ/YENİDEN YAZMAZ.
--   * Gerçek para (Google Play / Apple IAP) bu aşamada KAPALI kalır; hiçbir RPC
--     IAP başarısı/iadеsi taklit etmez, store_create_iap_intent çağrılmaz.
--
-- BÖLÜMLER:
--   0) Ön kontrol (preflight) + yardımcı listeler
--   1) crown / ornament kalıcı kuşanma (8 yuva; equipped_cosmetics nesne biçimi + yks.cosmetic_rpc)
--   1b) admin_store_upsert_item (canlı gövde korunarak 8 kategori)
--   2) Sunucu doğrulamalı ücretsiz ödül sistemi
--   3) Güvenli fotoğraflı profil arka planı (özel bucket + moderasyon)
--   4) Admin satın alma arama / yönetim
--   5) Güvenli satın alma iptali + coin iadesi (IAP kesinlikle iade edilmez)
--   6) Admin ürün hediye etme + envanterden kaldırma
--
-- 2026-12-17 CANLI DOĞRULAMA GÜNCELLEMESİ (salt okunur sorgularla):
--   * equipped_cosmetics jsonb ve değerler NESNE: {"<yuva>": {"name","rarity","item_id"}}
--   * guard_equipped_cosmetics GUC'u: yks.cosmetic_rpc='on'; guard_profile_sensitive: yks.coin_rpc='on'
--   * user_inventory: source NOT NULL (admin_grant/coin/iap_android/iap_ios), item_snapshot,
--     UNIQUE(user_id,item_id)
--   * store_purchases: payment_method (coin/google_play/apple_iap), status
--     (pending/completed/cancelled/failed/refunded; default YOK), coin_paid, try_paid, created_at
--   * coin_transactions.kind uzerinde CHECK YOK; coin_tx_idem tekil indeksi VAR
--   * store_items_category_check canlida 6 deger; 8'e genisletilir
--   * admin_store_upsert_item canli govdesi 6 kategori kabul ediyordu; 8'e genisletildi
--   * store_buy_with_coin ve store_catalog_list'te kategori kisiti YOK (dokunulmadi)
--   * store_equip_item / store_unequip_slot canli govdeleri alindi: payload 7 alanli nesne
--     (item_id,name,category,rarity,visual_key,image_url,preview_config), donus v_eq,
--     yks.cosmetic_rpc on/off. Taslak bu govdeleri korur; unequip yalniz 8 yuvaya genisletildi.
--   * store_price_history dogrulandi (13 kolon; PK, item_id FK cascade, actor_id FK set null;
--     idx_store_price_history_item(item_id,created_at desc))
--   * Eski tanimlarin yedegi: supabase/drafts/20261216_store_v4_stage2_eski_tanimlar_yedek.sql
-- ============================================================


-- ============================================================
-- 0) ÖN KONTROL (PREFLIGHT)
-- ============================================================
do $$
declare
  v_missing text[] := array[]::text[];
  v_t text;
  v_cats text;
  v_bad_status text;
  v_extra_cols text;
  v_has_uq boolean;
  v_con text;
begin
  -- 0.1 Gerekli tablolar
  if to_regclass('public.store_items') is null then v_missing := array_append(v_missing,'store_items'); end if;
  if to_regclass('public.user_inventory') is null then v_missing := array_append(v_missing,'user_inventory'); end if;
  if to_regclass('public.store_purchases') is null then v_missing := array_append(v_missing,'store_purchases'); end if;
  if to_regclass('public.profiles') is null then v_missing := array_append(v_missing,'profiles'); end if;
  if to_regclass('public.coin_transactions') is null then v_missing := array_append(v_missing,'coin_transactions'); end if;
  if to_regclass('public.admin_audit_log') is null then v_missing := array_append(v_missing,'admin_audit_log'); end if;
  if to_regclass('public.app_config') is null then v_missing := array_append(v_missing,'app_config'); end if;
  if to_regclass('public.study_sessions') is null then v_missing := array_append(v_missing,'study_sessions'); end if;
  if to_regclass('storage.buckets') is null then v_missing := array_append(v_missing,'storage.buckets'); end if;
  if to_regclass('storage.objects') is null then v_missing := array_append(v_missing,'storage.objects'); end if;
  if to_regclass('public.store_price_history') is null then v_missing := array_append(v_missing,'store_price_history'); end if;
  if cardinality(v_missing) > 0 then
    raise exception 'store_v4_stage2 on kontrol: eksik tablo/nesne: %', array_to_string(v_missing, ', ');
  end if;

  -- 0.2 Gerekli fonksiyonlar (mevcut güvenlik/audit altyapısı)
  if to_regprocedure('public.is_admin_auth()') is null then v_missing := array_append(v_missing,'function is_admin_auth()'); end if;
  if to_regprocedure('public.is_staff_auth()') is null then v_missing := array_append(v_missing,'function is_staff_auth()'); end if;
  if to_regprocedure('public.audit_log(text,uuid,text)') is null then v_missing := array_append(v_missing,'function audit_log(text,uuid,text)'); end if;
  if cardinality(v_missing) > 0 then
    raise exception 'store_v4_stage2 on kontrol: eksik fonksiyon: %', array_to_string(v_missing, ', ');
  end if;

  -- 0.3 Gerekli kolonlar
  if not exists (select 1 from information_schema.columns where table_schema='public' and table_name='store_items' and column_name in ('id','name','category','rarity','is_active') group by table_name having count(*)=5) then
    raise exception 'store_v4_stage2 on kontrol: store_items icinde id,name,category,rarity,is_active kolonlarindan biri eksik';
  end if;
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='user_inventory' and column_name in ('user_id','item_id')) <> 2 then
    raise exception 'store_v4_stage2 on kontrol: user_inventory(user_id,item_id) kolonlari eksik';
  end if;
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='store_purchases' and column_name in ('id','user_id','item_id')) <> 3 then
    raise exception 'store_v4_stage2 on kontrol: store_purchases(id,user_id,item_id) kolonlari eksik';
  end if;
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='profiles' and column_name in ('id','coins','equipped_cosmetics','xp','level')) <> 5 then
    raise exception 'store_v4_stage2 on kontrol: profiles(id,coins,equipped_cosmetics,xp,level) kolonlarindan biri eksik';
  end if;
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='coin_transactions' and column_name in ('user_id','amount','kind','ref','reason','actor_id','balance_after')) <> 7 then
    raise exception 'store_v4_stage2 on kontrol: coin_transactions beklenen kolonlardan biri eksik';
  end if;
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='study_sessions' and column_name in ('user_id','started_at','duration_seconds')) <> 3 then
    raise exception 'store_v4_stage2 on kontrol: study_sessions(user_id,started_at,duration_seconds) kolonlari eksik';
  end if;
  -- 0.3b Canli semada dogrulanan ek kolonlar (arama, iade ve envanter kaynagi icin zorunlu)
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='store_purchases' and column_name in ('payment_method','status','coin_paid','created_at')) <> 4 then
    raise exception 'store_v4_stage2 on kontrol: store_purchases(payment_method,status,coin_paid,created_at) kolonlarindan biri eksik';
  end if;
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='user_inventory' and column_name in ('source','item_snapshot')) <> 2 then
    raise exception 'store_v4_stage2 on kontrol: user_inventory(source,item_snapshot) kolonlari eksik';
  end if;
  if (select count(*) from information_schema.columns where table_schema='public' and table_name='profiles' and column_name in ('username','display_name')) <> 2 then
    raise exception 'store_v4_stage2 on kontrol: profiles(username,display_name) kolonlari eksik';
  end if;

  -- 0.4 Kolon tipleri: equipped_cosmetics jsonb olmali
  select udt_name into v_t from information_schema.columns where table_schema='public' and table_name='profiles' and column_name='equipped_cosmetics';
  if v_t is distinct from 'jsonb' then
    raise exception 'store_v4_stage2 on kontrol: profiles.equipped_cosmetics jsonb degil (%) — fonksiyonlar jsonb varsayiyor; elle uyarlanmali', coalesce(v_t,'yok');
  end if;

  -- 0.5 store_items.category text/varchar olmali (enum/domain ise elle genisletilmeli)
  select udt_name into v_t from information_schema.columns where table_schema='public' and table_name='store_items' and column_name='category';
  if v_t not in ('text','varchar') then
    raise exception 'store_v4_stage2 on kontrol: store_items.category text degil (%) — enum/domain ise yeni yuvalar elle eklenmeli', coalesce(v_t,'yok');
  end if;

  -- 0.6 Bilinmeyen kategori degeri varsa durdur (sessizce CHECK'e takilmasin)
  select string_agg(distinct category, ', ') into v_cats
  from public.store_items
  where category is not null
    and category not in ('frame','crown','theme','badge','name_effect','anim_effect','ornament','collectible');
  if v_cats is not null then
    raise exception 'store_v4_stage2 on kontrol: store_items.category bilinmeyen deger iceriyor: %', v_cats;
  end if;

  -- 0.7 store_purchases.status (varsa) text/varchar olmali; bilinmeyen deger olmamali
  select udt_name into v_t from information_schema.columns where table_schema='public' and table_name='store_purchases' and column_name='status';
  if v_t is not null and v_t not in ('text','varchar','bpchar') then
    raise exception 'store_v4_stage2 on kontrol: store_purchases.status text degil (%) — enum ise yeni durumlar elle eklenmeli', v_t;
  end if;
  select string_agg(distinct coalesce(to_jsonb(sp)->>'status',''), ', ') into v_bad_status
  from public.store_purchases sp
  where coalesce(to_jsonb(sp)->>'status','') not in ('','completed','pending','created','cancelled','canceled','refunded','failed');
  if v_bad_status is not null then
    raise exception 'store_v4_stage2 on kontrol: store_purchases.status bilinmeyen deger iceriyor: %', v_bad_status;
  end if;

  -- 0.8 user_inventory: (user_id,item_id) tekil indeks/kisit sart (on conflict icin)
  select exists (
    select 1
    from pg_index i
    join pg_class c on c.oid = i.indrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relname = 'user_inventory'
      and i.indisunique and i.indpred is null
      and (
        select array_agg(a.attname::text order by a.attname::text)
        from generate_subscripts(i.indkey, 1) s
        join pg_attribute a on a.attrelid = c.oid and a.attnum = i.indkey[s]
        where i.indkey[s] > 0
      ) = array['item_id','user_id']
  ) into v_has_uq;
  if not v_has_uq then
    raise exception 'store_v4_stage2 on kontrol: user_inventory(user_id,item_id) uzerinde tekil kisit/indeks bulunamadi (on conflict icin gerekli)';
  end if;

  -- 0.9 user_inventory: taslak (user_id,item_id,source,item_snapshot) yazar.
  --     Bu dort kolon disinda zorunlu (defaultsuz) kolon varsa durdur.
  select string_agg(column_name, ', ') into v_extra_cols
  from information_schema.columns
  where table_schema='public' and table_name='user_inventory'
    and is_nullable='NO' and column_default is null
    and is_identity='NO' and coalesce(is_generated,'NEVER')='NEVER'
    and column_name not in ('user_id','item_id','source','item_snapshot');
  if v_extra_cols is not null then
    raise exception 'store_v4_stage2 on kontrol: user_inventory beklenmeyen ek zorunlu kolon(lar) iceriyor: % — taslak (user_id,item_id,source,item_snapshot) yaziyor; elle uyarlanmali', v_extra_cols;
  end if;

  -- 0.9b user_inventory.source: taslagin kullandigi admin_grant degeri izinli olmali
  select pg_get_constraintdef(oid) into v_con
  from pg_constraint
  where conrelid='public.user_inventory'::regclass and contype='c'
    and pg_get_constraintdef(oid) ilike '%source%'
  limit 1;
  if v_con is not null and v_con not ilike '%admin_grant%' then
    raise exception 'store_v4_stage2 on kontrol: user_inventory.source CHECK admin_grant degerine izin vermiyor (%)', v_con;
  end if;

  -- 0.10 coin_transactions.kind uzerinde CHECK varsa durdur (store_refund icin elle genisletilmeli)
  select pg_get_constraintdef(oid) into v_con
  from pg_constraint
  where conrelid='public.coin_transactions'::regclass and contype='c'
    and pg_get_constraintdef(oid) ilike '%kind%'
  limit 1;
  if v_con is not null then
    raise exception 'store_v4_stage2 on kontrol: coin_transactions.kind uzerinde CHECK var (%); store_refund eklenmesi icin elle genisletilmeli', v_con;
  end if;

  raise notice 'store_v4_stage2 on kontrol BASARILI: beklenen tablo/kolon/fonksiyonlar mevcut';
end $$;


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


-- ============================================================
-- 2) SUNUCU DOĞRULAMALI ÜCRETSİZ ÖDÜL SİSTEMİ
-- ============================================================
-- Ödül tanımları app_config('store_free_rewards') içinde JSON olarak tutulur:
-- {
--   "reward_key": {
--     "item_id": "<store_items.id uuid>",
--     "active": true,
--     "min_level": 1,
--     "min_xp": 0,
--     "min_streak_days": 0,
--     "min_total_seconds": 0
--   }
-- }
-- Tüm eşikler SUNUCUDA doğrulanır; istemciden gelen hiçbir seviye/coin bilgisine
-- güvenilmez. Coin harcanmaz, sahte satın alma kaydı oluşturulmaz.
-- Varsayılan config boş nesnedir (sahte ödül tanımı eklenmez).

insert into public.app_config(key, value_json)
values ('store_free_rewards', '{}'::jsonb)
on conflict (key) do nothing;

create table if not exists public.store_free_reward_claims (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  reward_key text not null check (length(trim(reward_key)) between 1 and 80),
  item_id uuid not null,
  claimed_at timestamptz not null default now(),
  constraint store_free_reward_claims_uid_key unique (user_id, reward_key)
);
create index if not exists store_free_reward_claims_user_idx on public.store_free_reward_claims(user_id, claimed_at desc);

alter table public.store_free_reward_claims enable row level security;
revoke all on public.store_free_reward_claims from public, anon;
revoke insert, update, delete on public.store_free_reward_claims from authenticated;
grant select on public.store_free_reward_claims to authenticated;
drop policy if exists store_reward_claim_select_own on public.store_free_reward_claims;
create policy store_reward_claim_select_own on public.store_free_reward_claims
  for select to authenticated using (user_id = auth.uid());
drop policy if exists store_reward_claim_select_staff on public.store_free_reward_claims;
create policy store_reward_claim_select_staff on public.store_free_reward_claims
  for select to authenticated using (public.is_staff_auth());

-- Yardımcı: çalışma serisi (Europe/Istanbul gününe göre, günde >=60 sn oturum).
-- İstemciye AÇILMAZ (başka kullanıcının verisi sorgulanabilir olmasın diye).
create or replace function public.store_study_streak_days(p_uid uuid)
returns int language plpgsql security definer set search_path=public as $$
declare
  v_today date := (now() at time zone 'Europe/Istanbul')::date;
  v_last date;
  v_day date;
  v_streak int := 0;
begin
  if p_uid is null then return 0; end if;
  select max(d.day) into v_last
  from (
    select distinct (ss.started_at at time zone 'Europe/Istanbul')::date as day
    from public.study_sessions ss
    where ss.user_id = p_uid and ss.duration_seconds >= 60 and ss.started_at <= now()
  ) d;
  if v_last is null or v_last < v_today - 1 then return 0; end if;
  v_day := v_last;
  loop
    exit when not exists (
      select 1 from public.study_sessions ss
      where ss.user_id = p_uid and ss.duration_seconds >= 60
        and (ss.started_at at time zone 'Europe/Istanbul')::date = v_day
    );
    v_streak := v_streak + 1;
    v_day := v_day - 1;
  end loop;
  return v_streak;
end $$;
revoke all on function public.store_study_streak_days(uuid) from public, anon, authenticated;

drop function if exists public.store_claim_free_reward(text);
create function public.store_claim_free_reward(p_reward_key text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_cfg_all jsonb; v_cfg jsonb;
  v_item uuid; v_claim_id uuid; v_item_row jsonb;
  v_lvl int; v_xp bigint; v_streak int; v_secs bigint;
  v_min_lvl int; v_min_xp bigint; v_min_streak int; v_min_secs bigint;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_reward_key is null or length(trim(p_reward_key)) = 0 then raise exception 'reward_not_found'; end if;

  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards';
  v_cfg := v_cfg_all -> p_reward_key;
  if v_cfg is null or jsonb_typeof(v_cfg) <> 'object' then raise exception 'reward_not_found'; end if;
  if coalesce((v_cfg->>'active')::boolean, false) is not true then raise exception 'reward_inactive'; end if;

  begin
    v_item := (v_cfg->>'item_id')::uuid;
  exception when others then
    raise exception 'reward_item_missing';
  end;
  select to_jsonb(si) into v_item_row from public.store_items si where si.id = v_item;
  if v_item is null or v_item_row is null then
    raise exception 'reward_item_missing';
  end if;

  -- Idempotent: daha önce alınmışsa tekrar envanter/kayıt üretmez
  -- (ödül sonradan pasife alınsa bile daha önce alınmış ödül "already" döner)
  select id into v_claim_id from public.store_free_reward_claims where user_id = v_uid and reward_key = p_reward_key;
  if v_claim_id is not null then
    return jsonb_build_object('ok', true, 'already', true, 'reward_key', p_reward_key, 'item_id', v_item);
  end if;

  if coalesce((v_item_row->>'is_active')::boolean, false) is not true then
    raise exception 'reward_item_inactive';
  end if;

  -- Sunucu tarafı doğrulama: seviye, XP, çalışma serisi, toplam çalışma süresi
  select level, xp into v_lvl, v_xp from public.profiles where id = v_uid;
  if not found then raise exception 'auth_required'; end if;
  v_min_lvl := coalesce((v_cfg->>'min_level')::int, 1);
  v_min_xp := coalesce((v_cfg->>'min_xp')::bigint, 0);
  v_min_streak := coalesce((v_cfg->>'min_streak_days')::int, 0);
  v_min_secs := coalesce((v_cfg->>'min_total_seconds')::bigint, 0);
  if coalesce(v_lvl, 1) < v_min_lvl then raise exception 'reward_level_required'; end if;
  if coalesce(v_xp, 0) < v_min_xp then raise exception 'reward_xp_required'; end if;
  if v_min_streak > 0 then
    v_streak := public.store_study_streak_days(v_uid);
    if v_streak < v_min_streak then raise exception 'reward_streak_required'; end if;
  end if;
  if v_min_secs > 0 then
    select coalesce(sum(duration_seconds), 0) into v_secs from public.study_sessions where user_id = v_uid;
    if v_secs < v_min_secs then raise exception 'reward_study_required'; end if;
  end if;

  -- Yarış durumu: unique(user_id,reward_key) + on conflict do nothing
  insert into public.store_free_reward_claims(user_id, reward_key, item_id)
  values (v_uid, p_reward_key, v_item)
  on conflict (user_id, reward_key) do nothing
  returning id into v_claim_id;
  if v_claim_id is null then
    return jsonb_build_object('ok', true, 'already', true, 'reward_key', p_reward_key, 'item_id', v_item);
  end if;

  -- Envantere ekle (zaten sahipse çift kayıt oluşmaz)
  -- Canlı user_inventory.source NOT NULL + CHECK('admin_grant','coin','iap_android','iap_ios')
  insert into public.user_inventory(user_id, item_id, source, item_snapshot)
  values (v_uid, v_item, 'admin_grant', coalesce(v_item_row, '{}'::jsonb))
  on conflict (user_id, item_id) do nothing;

  perform public.audit_log('store_reward_claim', v_uid, 'reward=' || p_reward_key || ' item=' || v_item::text);
  return jsonb_build_object('ok', true, 'already', false, 'reward_key', p_reward_key, 'item_id', v_item);
end $$;
revoke all on function public.store_claim_free_reward(text) from public, anon;
grant execute on function public.store_claim_free_reward(text) to authenticated;

drop function if exists public.store_my_free_rewards();
create function public.store_my_free_rewards()
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_uid uuid := auth.uid();
  v_cfg_all jsonb;
  v_key text; v_cfg jsonb; v_item uuid; v_item_row jsonb;
  v_lvl int; v_xp bigint; v_streak int; v_secs bigint;
  v_claimed boolean; v_eligible boolean; v_block text[];
  v_arr jsonb := '[]'::jsonb;
begin
  if v_uid is null then raise exception 'auth_required'; end if;
  select level, xp into v_lvl, v_xp from public.profiles where id = v_uid;
  if not found then raise exception 'auth_required'; end if;
  select value_json into v_cfg_all from public.app_config where key = 'store_free_rewards';
  if v_cfg_all is null or jsonb_typeof(v_cfg_all) <> 'object' then
    return jsonb_build_object('ok', true, 'rewards', '[]'::jsonb);
  end if;
  v_streak := public.store_study_streak_days(v_uid);
  select coalesce(sum(duration_seconds), 0) into v_secs from public.study_sessions where user_id = v_uid;

  for v_key, v_cfg in select e.key, e.value from jsonb_each(v_cfg_all) e loop
    continue when jsonb_typeof(v_cfg) <> 'object';
    v_block := array[]::text[];
    begin
      v_item := (v_cfg->>'item_id')::uuid;
    exception when others then
      v_item := null;
    end;
    select to_jsonb(si) into v_item_row from public.store_items si where si.id = v_item;
    if v_item is null or v_item_row is null then
      v_block := array_append(v_block, 'item_missing');
    elsif coalesce((v_item_row->>'is_active')::boolean, false) is not true then
      -- store_claim_free_reward pasif ürünü reward_item_inactive ile reddeder
      v_block := array_append(v_block, 'item_inactive');
    end if;
    if coalesce((v_cfg->>'active')::boolean, false) is not true then v_block := array_append(v_block, 'inactive'); end if;
    if coalesce(v_lvl, 1) < coalesce((v_cfg->>'min_level')::int, 1) then v_block := array_append(v_block, 'level'); end if;
    if coalesce(v_xp, 0) < coalesce((v_cfg->>'min_xp')::bigint, 0) then v_block := array_append(v_block, 'xp'); end if;
    if v_streak < coalesce((v_cfg->>'min_streak_days')::int, 0) then v_block := array_append(v_block, 'streak'); end if;
    if v_secs < coalesce((v_cfg->>'min_total_seconds')::bigint, 0) then v_block := array_append(v_block, 'study_time'); end if;
    v_claimed := exists(select 1 from public.store_free_reward_claims where user_id = v_uid and reward_key = v_key);
    v_eligible := (cardinality(v_block) = 0);
    v_arr := v_arr || jsonb_build_array(jsonb_build_object(
      'reward_key', v_key,
      'item_id', v_item,
      'item_name', v_item_row->>'name',
      'item_category', v_item_row->>'category',
      'item_rarity', v_item_row->>'rarity',
      'min_level', coalesce((v_cfg->>'min_level')::int, 1),
      'min_xp', coalesce((v_cfg->>'min_xp')::bigint, 0),
      'min_streak_days', coalesce((v_cfg->>'min_streak_days')::int, 0),
      'min_total_seconds', coalesce((v_cfg->>'min_total_seconds')::bigint, 0),
      'active', coalesce((v_cfg->>'active')::boolean, false),
      'eligible', v_eligible,
      'claimed', v_claimed,
      'blockers', to_jsonb(v_block),
      'can_claim', v_eligible and not v_claimed
    ));
  end loop;
  return jsonb_build_object('ok', true, 'rewards', v_arr);
end $$;
revoke all on function public.store_my_free_rewards() from public, anon;
grant execute on function public.store_my_free_rewards() to authenticated;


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


-- ============================================================
-- 4) ADMIN SATIN ALMA ARAMA / YÖNETİM
-- ============================================================
-- store_purchases canlı yapısı (2026-12-17 doğrulandı):
--   id, user_id, item_id, payment_method (NOT NULL: coin/google_play/apple_iap),
--   status (NOT NULL, default yok: pending/completed/cancelled/failed/refunded),
--   coin_paid bigint NOT NULL DEFAULT 0, try_paid numeric NOT NULL DEFAULT 0,
--   expected_sku, intent_snapshot, receipt_hash, receipt_payload,
--   idempotency_key, verified_at, created_at timestamptz NOT NULL DEFAULT now().
-- Taslak yalnızca EKSİK yönetim kolonlarını ekler; mevcut kolonlara/verilere
-- dokunmaz. status varsayılanı EKLENMEZ (canlıda default yoktur).
alter table public.store_purchases add column if not exists cancelled_at timestamptz;
alter table public.store_purchases add column if not exists cancelled_by uuid;
alter table public.store_purchases add column if not exists cancel_reason text;
alter table public.store_purchases add column if not exists refunded_at timestamptz;
alter table public.store_purchases add column if not exists refund_amount bigint;
-- Canlıda created_at zaten var (NOT NULL DEFAULT now()); aşağıdaki satır no-op'tur.
alter table public.store_purchases add column if not exists created_at timestamptz not null default now();
create index if not exists store_purchases_created_idx on public.store_purchases(created_at desc);

-- status CHECK'i yalnız bilinen kısıt adıyla yenilenir; canlı değerlerin
-- tamamı (pending, completed, cancelled, failed, refunded) korunur.
alter table public.store_purchases drop constraint if exists store_purchases_status_check;
alter table public.store_purchases
  add constraint store_purchases_status_check
  check (status is null or status in ('completed','pending','created','cancelled','canceled','refunded','failed'));

drop function if exists public.admin_store_search_purchases(text, text, int, int);
create function public.admin_store_search_purchases(
  p_query text default null,
  p_status text default null,
  p_limit int default 25,
  p_offset int default 0
)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_q text := lower(trim(coalesce(p_query,'')));
  v_st text := lower(trim(coalesce(p_status,'')));
  v_lim int := least(greatest(coalesce(p_limit, 25), 1), 100);
  v_off int := greatest(coalesce(p_offset, 0), 0);
  v_out jsonb;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;

  with base as (
    select sp.id, sp.user_id, sp.item_id, sp.created_at,
           sp.payment_method, sp.status, sp.coin_paid, sp.try_paid,
           sp.idempotency_key, sp.expected_sku, sp.receipt_hash,
           sp.refund_amount, sp.cancel_reason, sp.cancelled_at, sp.refunded_at,
           p.username, p.display_name, si.name as item_name_cur
    from public.store_purchases sp
    left join public.profiles p on p.id = sp.user_id
    left join public.store_items si on si.id = sp.item_id
  ),
  filt as (
    select b.* from base b
    where (
      v_q = ''
      or lower(coalesce(b.username,'')) like '%' || v_q || '%'
      or lower(coalesce(b.display_name,'')) like '%' || v_q || '%'
      or lower(coalesce(b.item_name_cur,'')) like '%' || v_q || '%'
      or lower(coalesce(b.status,'completed')) like '%' || v_q || '%'
      or lower(coalesce(b.payment_method,'')) like '%' || v_q || '%'
      or lower(coalesce(b.idempotency_key,'')) like '%' || v_q || '%'
      or lower(coalesce(b.expected_sku,'')) like '%' || v_q || '%'
      or lower(coalesce(b.receipt_hash,'')) like '%' || v_q || '%'
      or b.id::text like '%' || v_q || '%'
      or b.user_id::text = v_q
    )
    and (v_st = '' or lower(coalesce(b.status,'completed')) = v_st)
  )
  select jsonb_build_object(
    'ok', true,
    'total', (select count(*) from filt),
    'limit', v_lim,
    'offset', v_off,
    'rows', coalesce((
      select jsonb_agg(q.x order by q.ts desc nulls last)
      from (
        select jsonb_build_object(
          'id', f.id,
          'user_id', f.user_id,
          'username', f.username,
          'display_name', f.display_name,
          'item_id', f.item_id,
          'item_name', coalesce(f.item_name_cur, 'Urun'),
          'payment_method', f.payment_method,
          'coin_paid', f.coin_paid,
          'try_paid', f.try_paid,
          'status', coalesce(f.status, 'completed'),
          'idempotency_key', f.idempotency_key,
          'expected_sku', f.expected_sku,
          'receipt_hash', f.receipt_hash,
          'refund_amount', f.refund_amount,
          'cancel_reason', f.cancel_reason,
          'cancelled_at', f.cancelled_at,
          'refunded_at', f.refunded_at,
          'created_at', f.created_at
        ) as x,
        f.created_at as ts
        from filt f
        order by f.created_at desc nulls last
        limit v_lim offset v_off
      ) q
    ), '[]'::jsonb)
  ) into v_out;
  return v_out;
end $$;
revoke all on function public.admin_store_search_purchases(text, text, int, int) from public, anon;
grant execute on function public.admin_store_search_purchases(text, text, int, int) to authenticated;


-- ============================================================
-- 5) GÜVENLİ SATIN ALMA İPTALİ + COIN İADESİ
-- ============================================================
-- * Yalnızca admin; satır FOR UPDATE ile kilitlenir (atomik).
-- * Yalnızca tamamlanmış COIN satın alması iade edilir; IAP (Google Play /
--   App Store) iadeleri bu taslakta BLOKLANIR (not_refundable_iap). Gerçek para
--   iadesi ilgili mağaza konsolundan yapılır; RPC sahte IAP iadesi üretmez.
-- * Coin iadesi profiles.coins + coin_transactions(kind='store_refund',
--   ref='store_refund:<purchase_id>') ile yapılır; coin_tx_idem tekil indeksi
--   çift iadeyi veritabanı seviyesinde de engeller.
-- * Satın alma satırı SİLİNMEZ; status='refunded' + iptal/iade alanları yazılır.
-- * Envanter yalnızca ürünün başka bir kaynağı (başka tamamlanmış satın alma,
--   hediye, ücretsiz ödül) yoksa kaldırılır; kuşanılmışsa yuvadan çıkarılır.

drop function if exists public.admin_store_cancel_purchase(uuid, text);
create function public.admin_store_cancel_purchase(p_purchase_id uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path=public as $$
declare
  v_row public.store_purchases%rowtype;
  v_src text; v_status text; v_reason text;
  v_uid uuid; v_item uuid;
  v_amt bigint; v_bal bigint; v_new bigint; v_check bigint;
  v_ref text;
  v_other_src boolean := false;
  v_removed boolean := false;
  v_eq jsonb; v_keys text[]; v_key text; v_val jsonb; v_uneq text := null;
begin
  if auth.uid() is null then raise exception 'auth_required'; end if;
  if not public.is_admin_auth() then raise exception 'only_admin'; end if;
  if p_purchase_id is null then raise exception 'purchase_not_found'; end if;

  -- Guard'lar yalnız yetki doğrulandıktan sonra, transaction-local açılır.
  perform set_config('yks.coin_rpc','on',true);
  perform set_config('yks.cosmetic_rpc','on',true);

  select * into v_row from public.store_purchases where id = p_purchase_id for update;
  if not found then raise exception 'purchase_not_found'; end if;
  v_uid := v_row.user_id;
  v_item := v_row.item_id;
  v_status := lower(coalesce(v_row.status,'completed'));
  -- Canlıda payment_method NOT NULL'dır (coin / google_play / apple_iap).
  v_src := lower(coalesce(v_row.payment_method,''));
  v_reason := coalesce(nullif(trim(coalesce(p_reason,'')),''), 'admin_cancel');
  v_ref := 'store_refund:' || p_purchase_id::text;

  -- Idempotent: daha önce iade edilmişse çift iade etmez
  if v_status in ('cancelled','canceled','refunded') then
    if exists(select 1 from public.coin_transactions where user_id = v_uid and kind = 'store_refund' and ref = v_ref) then
      select coins into v_bal from public.profiles where id = v_uid;
      return jsonb_build_object('ok', true, 'already', true, 'purchase_id', p_purchase_id,
        'refunded', 0, 'new_balance', v_bal, 'removed_inventory', false);
    end if;
    raise exception 'already_cancelled';
  end if;

  -- Gerçek para (IAP) satırları ASLA coin iadesine dönüşmez; yalnızca
  -- payment_method='coin' satırı iade edilir.
  if v_src in ('google_play','apple_iap','app_store','apple') or v_src like 'iap%' then
    raise exception 'not_refundable_iap';
  end if;
  if v_src <> 'coin' then raise exception 'not_refundable'; end if;
  if v_status <> 'completed' then raise exception 'not_refundable'; end if;

  -- Yalnızca coin_paid (coin cinsinden, bigint) iade edilir.
  -- try_paid TL tutarıdır; iade hesabına asla girmez.
  v_amt := coalesce(v_row.coin_paid, 0);
  if v_amt <= 0 then raise exception 'not_refundable'; end if;

  -- Coin iadesi (kilit + yaz + doğrula). Profil satırı burada kilitlenir;
  -- envanter/equipped işlemleri de aynı kilit altında yapılır.
  select coins into v_bal from public.profiles where id = v_uid for update;
  if not found or v_bal is null then raise exception 'no_user'; end if;
  v_new := v_bal + v_amt;
  update public.profiles set coins = v_new where id = v_uid;
  select coins into v_check from public.profiles where id = v_uid;
  if v_check is distinct from v_new then raise exception 'coin_write_failed expected=% actual=%', v_new, v_check; end if;
  insert into public.coin_transactions(user_id, amount, kind, ref, reason, actor_id, balance_after)
  values (v_uid, v_amt, 'store_refund', v_ref, left(v_reason, 200), auth.uid(), v_new);

  -- Envanter: ürün başka bir kaynaktan da sahipleniliyor mu?
  if v_item is not null then
    select
      exists(
        select 1 from public.store_purchases sp
        where sp.user_id = v_uid and sp.item_id = v_item and sp.id <> p_purchase_id
          and lower(coalesce(to_jsonb(sp)->>'status','completed')) not in ('cancelled','canceled','refunded','failed')
      )
      or exists(select 1 from public.store_gifts g where g.user_id = v_uid and g.item_id = v_item)
      or exists(select 1 from public.store_free_reward_claims c where c.user_id = v_uid and c.item_id = v_item)
    into v_other_src;

    if not v_other_src then
      delete from public.user_inventory where user_id = v_uid and item_id = v_item;
      if found then v_removed := true; end if;

      select equipped_cosmetics into v_eq from public.profiles where id = v_uid for update;
      if v_eq is not null and jsonb_typeof(v_eq) = 'object' then
        v_keys := array(select jsonb_object_keys(v_eq));
        foreach v_key in array v_keys loop
          v_val := v_eq -> v_key;
          -- Canlı biçim: {"item_id": "<uuid>", ...} nesnesi.
          -- Geriye dönük uyum: eski düz string/sayı değerler de eşleştirilir.
          if (jsonb_typeof(v_val) = 'object' and (v_val ->> 'item_id') = v_item::text)
             or (jsonb_typeof(v_val) in ('string','number') and (v_val #>> '{}') = v_item::text) then
            v_eq := v_eq - v_key;
            v_uneq := v_key;
          end if;
        end loop;
        if v_uneq is not null then
          update public.profiles set equipped_cosmetics = v_eq where id = v_uid;
        end if;
      end if;
    end if;
  end if;

  update public.store_purchases
    set status = 'refunded',
        cancelled_at = now(),
        cancelled_by = auth.uid(),
        cancel_reason = left(v_reason, 200),
        refunded_at = now(),
        refund_amount = v_amt
    where id = p_purchase_id;

  perform public.audit_log('store_purchase_cancel', v_uid,
    'purchase=' || p_purchase_id::text || ' item=' || coalesce(v_item::text,'-') ||
    ' refund=' || v_amt::text || ' removed_inventory=' || v_removed::text ||
    ' kept_other_source=' || v_other_src::text || ' unequipped=' || coalesce(v_uneq,'-') ||
    ' reason=' || v_reason);

  return jsonb_build_object(
    'ok', true, 'already', false, 'purchase_id', p_purchase_id,
    'user_id', v_uid, 'item_id', v_item,
    'refunded', v_amt, 'new_balance', v_new,
    'removed_inventory', v_removed, 'kept_other_source', v_other_src,
    'unequipped_slot', v_uneq
  );
end $$;
revoke all on function public.admin_store_cancel_purchase(uuid, text) from public, anon;
grant execute on function public.admin_store_cancel_purchase(uuid, text) to authenticated;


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
