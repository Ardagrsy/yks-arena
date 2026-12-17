<!-- OKUMA PARCASI: Özet + 1) Arama sonucu ve ön kontrol · Kaynak: docs/store_v4_asama2_analiz.md satir 1-34 -->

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

