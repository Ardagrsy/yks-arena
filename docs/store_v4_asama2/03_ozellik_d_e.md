<!-- OKUMA PARCASI: 2) Özellik D (admin arama) ve E (iptal + iade) · Kaynak: docs/store_v4_asama2_analiz.md satir 70-90 -->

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

