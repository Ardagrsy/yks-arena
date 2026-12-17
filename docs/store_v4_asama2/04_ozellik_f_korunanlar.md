<!-- OKUMA PARCASI: 2) Özellik F (hediye/kaldırma) + 3) Korunan sistemler · Kaynak: docs/store_v4_asama2_analiz.md satir 91-104 -->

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

