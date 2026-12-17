# Mağaza v4 — Aşama 2 Hazırlık Analizi (SQL çalıştırılmadı)

Tarih: 2026-12-16 · Dal: `gelistirme` · HEAD: `ebdfeb7` (Aşama 1 korunuyor)
Taslak migration: `supabase/migrations/20261216_store_v4_stage2.sql` (ÇALIŞTIRILMADI, onay bekliyor)

## 1) Arama sonucu: `YKS_ARENA_STORE_FINAL.sql` (7 parça) BULUNAMADI

Aranan yerler: proje klasörü, `/home/ubuntu` (gizli dizinler dahil), yedekler (`index.html.bak-*`), `supabase/`, `supabase/migrations/` (34 SQL), `/tmp`, `/var/tmp`, `/root`, `/opt`, `/srv`, `/mnt`, `/media`; Git: tüm commit'lerde dosya adı geçmişi (`git log --all --name-only`), içerik araması (`-S YKS_ARENA_STORE_FINAL`), dallar (yalnız `gelistirme`), stash/tag (yok), `git fsck --no-reflogs` (dangling yok).

Sonuç:
- `YKS_ARENA_STORE_FINAL.sql` ve parçaları çalışma alanında, yedeklerde veya Git geçmişinde **yok**.
- `store_items`, `store_equip_item`, `store_buy_with_coin` gibi tanımlar yalnızca `index.html` (istemci çağrıları) ve yedeklerinde geçiyor; hiçbir `.sql` dosyasında geçmiyor.
- "YKS_ARENA_STORE_FINAL" metni yalnızca `e3f6a00` commit'inde `AGENTS.md` notunda ve `index.html` yorumunda geçiyor.
- `supabase/migrations` içinde mağaza tablosu/RPC'si oluşturan migration yok; tek diğer SQL `supabase/social_schema.sql`.

**Eksik dosyalar:** `YKS_ARENA_STORE_FINAL.sql` ve 1–7. parçaları (parça adları bilinmiyor).
Bu yüzden kurulu `store_items`, `user_inventory`, `store_purchases` kolon/kısıtlarının ve mevcut `store_*` / `admin_store_*` RPC gövdelerinin kesin hali **doğrulanmadı**; aşağıdaki taslak çalışma alanındaki diğer migration'lardan ve istemci sözleşmelerinden çıkarılan varsayımlarla yazıldı.

### Taslağın dayandığı doğrulanmış kalıplar (mevcut migration'lar)
- `coin_transactions(id, user_id, amount, kind default 'adjust', ref, reason, actor_id, balance_after, created_at)` + tekil indeks `coin_tx_idem(user_id, kind, ref) where ref is not null` (`20261213_security_admin_coin.sql`).
- `admin_audit_log(id, actor_id, action, target_id, details, created_at)` + `audit_log(p_action, p_target, p_details)`.
- `guard_profile_sensitive()` + `trg_guard_profile` (`fix32`/`fix34`): rol/coin/ban/tema değişimini engeller; `yks.coin_rpc='on'` veya superuser rolleri istisna. `admin_coin_adjust` deseni: `set_config('yks.coin_rpc','on',true)` → `is_admin_auth()` → `select coins ... for update` → yaz → tekrar okuyup doğrula → `coin_transactions` + `audit_log`.
- `is_admin_auth()`, `is_staff_auth()`, `app_config(key, value_json, updated_at, updated_by)`.
- `profiles`: `id, username, display_name, avatar_url, xp, level, coins, role, profile_theme, equipped_cosmetics, banned_until, chat_banned_until, created_at` (istemci select listesi); `equipped_cosmetics` tipi taslakta `jsonb` varsayıldı (ön kontrol doğrular).
- `study_sessions(id, user_id, subject, topic_id, started_at, ended_at, duration_seconds, created_at)` (`20261212_focus_social.sql`). Soru/deneme tablosu bulunamadı; ücretsiz ödül eşikleri bu yüzden `profiles.level/xp` + `study_sessions` süre/seri üzerinden doğrulanıyor.
- İstemci RPC sözleşmeleri: `store_catalog_list(p_include_inactive)`, `store_my_inventory()`, `store_my_purchases()`, `store_buy_with_coin(p_item_id, p_ref)`, `store_equip_item(p_item_id)`, `store_unequip_slot(p_slot)`, `admin_store_stats()`, `admin_store_upsert_item(...)`, `admin_store_update_pricing(...)`, `admin_store_toggle_flags(...)`, `admin_store_delete_item(...)`; public bucket `store-assets`.

### Taslak ön kontrolünün durduracağı durumlar (preflight)
- Zorunlu tablo/kolon/fonksiyon eksikse (`store_items`, `user_inventory`, `store_purchases`, `profiles`, `coin_transactions`, `admin_audit_log`, `app_config`, `study_sessions`, `storage.buckets/objects`, `is_admin_auth`, `is_staff_auth`, `audit_log`).
- `profiles.equipped_cosmetics` jsonb değilse; `store_items.category` text/varchar değilse (enum/domain ise); `store_purchases.status` varsa text değilse.
- `store_items.category` içinde 8 yuva dışında değer varsa; `store_purchases.status` bilinen değerler dışında bir değer içeriyorsa.
- `user_inventory(user_id,item_id)` üzerinde tekil kısıt/indeks yoksa veya `user_inventory`'de `user_id,item_id` dışında zorunlu (defaultsuz) kolon varsa.
- `coin_transactions.kind` üzerinde CHECK varsa (store_refund için elle genişletilmeli).

## 2) Özellik bazlı değişiklikler

### A) crown ve ornament için kalıcı kuşanma
- **Tablo/kolon:** Yok. `equipped_cosmetics` JSONB `{yuva: item_id}` biçimi korunur; mevcut 6 yuva verisi aynen geçerli.
- **Constraint:** `store_items.category` CHECK'i 8 yuva olacak şekilde yenilenir: `frame, crown, theme, badge, name_effect, anim_effect, ornament, collectible` (adı bilinmediği için `category` içeren tüm CHECK'ler dinamik bulunup kaldırılır, yeni `store_items_category_check` eklenir).
- **Trigger:** Yok.
- **RPC:** `store_equip_item(p_item_id)` ve `store_unequip_slot(p_slot)` aynı imzayla drop+create edilir; `public.store_slot_list()` yardımcı fonksiyonu 8 yuvayı döndürür (iç kullanım, çağrı yetkisi kapalı). Kuşanma: ürün var mı → kategori 8 yuvadan biri mi (`invalid_category`) → `user_inventory`'de sahip mi (`not_owned`) → profil satırı `for update` → JSONB güncelle. Çıkarma: yuva geçerli mi (`invalid_slot`) → anahtar silinir.
- **Doğrulanması gereken:** Kurulu `store_buy_with_coin`, `admin_store_upsert_item`, `store_catalog_list` gövdelerinde ayrı kategori beyaz listesi varsa yeni yuvalar için güncellenmeli; taslak bu fonksiyonlara dokunmuyor.

### B) Sunucu doğrulamalı ücretsiz ödül sistemi
- **Tablo:** `store_free_reward_claims(id, user_id FK profiles cascade, reward_key, item_id, claimed_at)`; `unique(user_id, reward_key)`; `user_id, claimed_at desc` indeksi. `item_id` FK'sız (ürün silinse de talep geçmişi kalır).
- **Kolon:** Yok. Ödül tanımları `app_config` anahtarı `store_free_rewards` JSON'unda (varsayılan boş `{}`, sahte ödül eklenmez). Şema: `{ "<reward_key>": { item_id, active, min_level, min_xp, min_streak_days, min_total_seconds } }`.
- **Constraint:** `reward_key` uzunluk 1–80; unique `(user_id, reward_key)`.
- **Trigger/RLS:** RLS açık; `authenticated` yalnızca kendi taleplerini (ve staff tümünü) `select` edebilir; insert/update/delete grant'i kapalı — yazma sadece SECURITY DEFINER RPC ile.
- **RPC:**
  - `store_claim_free_reward(p_reward_key)`: giriş kontrolü → config'ten ödül → aktif mi → ürün var mı → daha önce alınmış mı (idempotent `already:true`) → `profiles.level/xp`, `store_study_streak_days(auth.uid())`, `sum(study_sessions.duration_seconds)` sunucuda doğrulanır → `insert ... on conflict (user_id,reward_key) do nothing` → `user_inventory`'ye `on conflict do nothing` eklenir → `audit_log('store_reward_claim', ...)`. Coin harcanmaz, coin_transactions'a yazılmaz.
  - `store_my_free_rewards()`: her ödül için item adı/kategori/nadirlik, eşikler, `eligible`, `claimed`, `blockers`, `can_claim` döndürür.
  - `store_study_streak_days(p_uid)`: iç yardımcı (Europe/Istanbul gününe göre, günde ≥60 sn oturumla kesintisiz gün sayısı); `authenticated` dahil herkese kapalı.
- **Hata kodları:** `reward_not_found`, `reward_inactive`, `reward_item_missing`, `reward_level_required`, `reward_xp_required`, `reward_streak_required`, `reward_study_required`.

### C) Güvenli fotoğraflı profil arka planı
- **Storage:** `profile-backgrounds` bucket'ı `public=false`, 5 MB limit, `image/jpeg|png|webp`. Yol biçimi `<auth.uid()>/<dosya>`.
- **Tablo:** `profile_background_photos(id, user_id FK profiles cascade, storage_path, mime_type, size_bytes, status, visibility, reject_reason, reviewed_by, reviewed_at, created_at, updated_at)`.
- **Constraint:** `status in ('pending','approved','rejected')`, `visibility in ('private','public')`, `size_bytes between 1 and 5242880`, `storage_path like user_id::text || '/%'`; unique `storage_path`; indeks `(user_id, created_at desc)`.
- **Kolon:** `profiles.profile_background_photo_id uuid` + FK `on delete set null` (mevcut kolonlara dokunulmaz).
- **Trigger:** `trg_guard_profile_bg` / `guard_profile_bg_photo()` before update on profiles: `profile_background_photo_id` yalnızca `yks.profile_bg_rpc='on'` veya superuser rolleriyle değişebilir (doğrudan istemci UPDATE'i `profile_bg_locked`).
- **RLS:** Tabloda select: kendi fotoğrafları, `approved + public` olanlar, staff; yazma grant'i yok. Storage politikaları: insert/update/delete yalnızca kendi klasörü (insert'te uzantı kontrolü); select kendi klasörü + staff + `approved + public` tablo kaydı olan yollar. Public bucket olmadığı için başkalarına gösterim `createSignedUrl` ile yapılır (istemci aşaması).
- **RPC:**
  - `profile_bg_photo_register(p_path, p_mime, p_size)`: yol auth.uid() ile başlamalı, `..` yok, mime/boyut kontrolü, nesnenin `storage.objects` içinde gerçekten yüklendiği doğrulanır, kayıt `pending/private` açılır.
  - `profile_bg_photo_select(p_photo_id)`: yalnızca kendi fotoğrafı, `rejected` olamaz; `null` aktif arka planı temizler.
  - `profile_bg_photo_set_visibility(p_photo_id, p_visibility)`: `public` için `status='approved'` şartı.
  - `profile_bg_photo_remove(p_photo_id)`: aktif referansı temizler, DB kaydını siler, storage_path döndürür (dosyayı sahibi storage API ile siler).
  - `profile_bg_photo_moderate(p_photo_id, p_decision, p_reason)`: admin/staff; `approved|rejected`; reddedilince görünürlük `private` ve aktif arka plan referansı temizlenir; `audit_log('profile_bg_moderate', ...)`.
- **Doğrulanması gereken:** `storage.objects` üzerinde politika yazma yetkisi (migration sahibi), bucket kolonları (`file_size_limit`, `allowed_mime_types`), mevcut storage politikalarıyla ad çakışması (yeni politika adları `pbg_*` önekli).

### D) Admin satın alma arama ve yönetimi
- **Tablo:** Yok.
- **Kolon (yalnızca eksikse eklenir):** `store_purchases.status text default 'completed'`, `created_at timestamptz not null default now()`, `cancelled_at`, `cancelled_by`, `cancel_reason`, `refunded_at`, `refund_amount bigint`. Mevcut satırlar/kolonlar değiştirilmez.
- **Constraint:** `status` içeren eski CHECK'ler kaldırılıp `completed, pending, created, cancelled, canceled, refunded, failed` değerlerini kapsayan `store_purchases_status_check` eklenir. `(created_at desc)` ve `(user_id)` indeksleri.
- **Trigger:** Yok.
- **RPC:** `admin_store_search_purchases(p_query, p_status, p_limit, p_offset)` (limit 1–100, offset ≥0; yalnız admin). Kullanıcı adı, görünen ad, ürün adı, durum, ref, satın alma id, user_id üzerinde arama; `to_jsonb(sp)` ile `source/payment_method/method`, `coin_price/price_paid` farklılıklarını tolere eder; `{ok, total, limit, offset, rows}` döner. `rows` alanları istemcinin `storePurchaseRowHtml` beklediği alanlarla uyumlu (`id, user_id, username, display_name, item_id, item_name, coin_price, price_paid, price_try, source, status, ref, refund_amount, cancel_reason, cancelled_at, refunded_at, created_at`).

### E) Güvenli satın alma iptali ve coin iadesi
- **Tablo/Kolon/Constraint/Trigger:** D bölümündeki `store_purchases` kolon ve status CHECK'i kullanılır.
- **RPC:** `admin_store_cancel_purchase(p_purchase_id, p_reason)`:
  - `yks.coin_rpc='on'` + `auth.uid()` + `is_admin_auth()` (`only_admin`).
  - Satın alma satırı `for update`; yoksa `purchase_not_found`.
  - Zaten `cancelled/canceled/refunded` ise ve `coin_transactions(kind='store_refund', ref='store_refund:<id>')` varsa `already:true` döner (çift iade yok); yoksa `already_cancelled`.
  - Kaynak `iap*`/`google_play`/`app_store`/`apple` ise `not_refundable_iap`; kaynak `coin` değilse veya durum `completed` değilse `not_refundable`.
  - İade tutarı `coin_price` (yoksa `price_paid`); 0 ise `not_refundable`.
  - Profil satırı `for update` → `coins = coins + tutar` → tekrar okuma doğrulaması (`coin_write_failed`) → `coin_transactions(user_id, +tutar, 'store_refund', 'store_refund:<purchase_id>', reason, auth.uid(), balance_after)`. `coin_tx_idem` tekil indeksi ikinci iadeyi DB seviyesinde de reddeder.
  - Envanter: başka tamamlanmış satın alma, hediye (`store_gifts`) veya ücretsiz ödül (`store_free_reward_claims`) yoksa `user_inventory` satırı silinir ve `equipped_cosmetics` içinde bu item'a ait yuva temizlenir; varsa envanter korunur (`kept_other_source:true`).
  - Satın alma satırı silinmez: `status='refunded'`, `cancelled_at/by`, `cancel_reason`, `refunded_at`, `refund_amount`.
  - `audit_log('store_purchase_cancel', kullanıcı, 'purchase=... item=... refund=... removed_inventory=... kept_other_source=... unequipped=... reason=...')`.
  - Tek transaction: herhangi bir hata tüm adımları geri alır.

### F) Admin ürün hediye etme ve envanterden kaldırma
- **Tablo:** `store_gifts(id, user_id FK profiles cascade, item_id (FK'sız), granted_by, reason, created_at)`; indeks `(user_id, created_at desc)`, `(item_id)`. RLS: kullanıcı kendi hediyelerini, staff tümünü görür; yazma grant'i yok.
- **Kolon/Constraint/Trigger:** Yok.
- **RPC:**
  - `admin_store_gift_item(p_user, p_item, p_reason)`: giriş + `is_admin_auth()`; kullanıcı/ürün varlığı; `user_inventory`'ye `on conflict do nothing` (zaten sahipse `already:true`, hediye kaydı/audit yazılmaz); yeni ise `store_gifts` + `audit_log('store_gift_item', ...)`. Coin düşülmez, `store_purchases`'a sahte satır yazılmaz.
  - `admin_store_remove_inventory(p_user, p_item, p_reason)`: giriş + `is_admin_auth()`; sebep zorunlu (`reason_required`); `user_inventory` kaydı yoksa `not_owned`; silinir; `equipped_cosmetics` içindeki eşleşen yuvalar temizlenir; `audit_log('store_remove_inventory', ...)`. Satın alma, hediye, ödül ve coin geçmişine dokunulmaz.

## 3) Korunan mevcut sistemler
- **Coin:** `profiles.coins` + `guard_profile_sensitive` + `coin_transactions` (`balance_after`, `actor_id`) aynen kullanılır; yeni tek `kind` değeri `store_refund`. Mevcut `store_buy_with_coin`, `admin_coin_adjust`, joker/ödül akışlarına dokunulmaz.
- **Envanter:** `user_inventory` yalnızca ekleme (`on conflict do nothing`) ve yetkili kaldırma işlemleriyle değişir; mevcut satırlar taşınmaz/silinmez.
- **Satın alma geçmişi:** Kayıtlar silinmez; yalnızca iptal/iade alanları eklenir.
- **Profiller:** Mevcut kolonlara dokunulmaz; yalnızca `profile_background_photo_id` eklenir ve yeni trigger yalnızca bu kolonu korur.
- **Audit:** Tüm yeni admin/ödül işlemleri `admin_audit_log`'a yazılır.

## 4) Güvenlik kontrolleri (özet)
1. Tüm yeni fonksiyonlar `security definer set search_path=public`; `public, anon` için `revoke all`, `authenticated` için yalnızca gerekli `grant execute`.
2. Kullanıcı RPC'lerinde `auth.uid()` zorunlu; admin RPC'lerinde `is_admin_auth()`, fotoğraf moderasyonunda `is_admin_auth() or is_staff_auth()`.
3. Yeni tablolarda RLS açık; `authenticated` için yalnızca `select` (kendi satırı / onaylı-public / staff) grant'i; yazma yalnızca SECURITY DEFINER RPC.
4. Storage: özel bucket (`public=false`), yol `<uid>/...` zorunluluğu, mime/boyut sınırı, nesne varlığı doğrulaması; başka kullanıcının klasörüne erişim yok; moderasyon reddinde aktif referans temizliği.
5. Coin iadesi: `yks.coin_rpc='on'` + `for update` kilitleri + yaz-sonra-oku doğrulaması + `coin_tx_idem` tekil indeksi + `ref='store_refund:<purchase_id>'`.
6. Idempotentlik: ödül `unique(user_id,reward_key)` + `on conflict do nothing`; envanter `on conflict (user_id,item_id) do nothing`; iptal `status` + `coin_transactions` kontrolü; DDL'lerde `if not exists` / drop+recreate.
7. IAP: hiçbir fonksiyon gerçek para iadesi/başarısı üretmez; `not_refundable_iap` ile açıkça reddeder.
8. Ön kontrol bloğu: şema beklenenden farklıysa hiçbir DDL uygulanmadan hata verir.
9. İstemciye açılmayan iç yardımcılar: `store_slot_list()`, `store_study_streak_days(uuid)`.

## 5) Açık noktalar / onay öncesi doğrulanması gerekenler
- Kurulu 7 parçalı SQL elimizde olmadığı için `store_items.category` kısıt adı, `store_purchases` kolon adları (`source`/`payment_method`/`method`), `store_equip_item`/`store_unequip_slot`/`store_buy_with_coin` gövdeleri, `user_inventory` tekil kısıtı ve ek zorunlu kolonları, `equipped_cosmetics` tipi ve `profiles.xp/level` varlığı **kesin değil**.
- Öneri: 7 parçalı `YKS_ARENA_STORE_FINAL.sql` (veya kurulu şemanın `pg_dump --schema-only` çıktısı) paylaşılırsa taslak birebir doğrulanır; ardından önce yalnız ön kontrol bloğu çalıştırılıp ("raise notice" ile) sonuç görülebilir.
- İstemci tarafı (Aşama 2 UI) henüz yazılmadı: yeni RPC'ler için `storeErrText` mesajları, admin satın alma arama/iptal/hediye/envanter kaldırma ekranları, ücretsiz ödül butonları, fotoğraf yükleme + `createSignedUrl` gösterimi ve moderasyon ekranı onay sonrası yapılacak.
