<!-- OKUMA PARCASI: 4) Güvenlik kontrolleri + 5) Açık noktalar · Kaynak: docs/store_v4_asama2_analiz.md satir 105-119 -->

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
