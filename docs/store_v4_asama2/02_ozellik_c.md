<!-- OKUMA PARCASI: 2) Özellik C (fotoğraflı arka plan) · Kaynak: docs/store_v4_asama2_analiz.md satir 55-69 -->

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

