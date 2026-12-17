-- ============================================================
-- OKUMA PARÇASI (OTOMATİK ÜRETİLDİ) — ÇALIŞTIRILMAZ
-- Kaynak: supabase/migrations/20261216_store_v4_stage2.sql
-- Bu parça tek başına çalıştırılmaz; tam dosya tek transaction'da çalıştırılır.
-- ============================================================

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


