<!-- OKUMA PARCASI: 2) Özellik A (kuşanma) ve B (ücretsiz ödül) · Kaynak: docs/store_v4_asama2_analiz.md satir 35-54 -->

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

