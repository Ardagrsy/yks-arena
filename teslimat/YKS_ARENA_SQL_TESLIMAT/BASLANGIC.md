# YKS ARENA — SQL Teslimatı Başlangıç Rehberi

Bu pakette veritabanına uygulamanız gereken SQL dosyaları, sırası ve kontrol sorguları var.
**Hiçbir SQL sizin adınıza çalıştırılmadı.** Aşağıdaki adımları Supabase panelinde siz uygulayacaksınız (yaklaşık 5–10 dakika).

## Paketteki klasörler

| Klasör | İçerik |
|---|---|
| `GEREKLI_SQL/` | **Her durumda** çalıştırılacak 2 dosya. Sırası: önce `01_`, sonra `02_`. |
| `KOSULLU_SQL/` | **Normalde çalıştırılmaz.** Yalnız ön kontrol "eksik" derse çalıştırılır (20261217 → 20261218 → 20261219). |
| `KONTROL_SQL/` | Salt okunur sorgular: `00_` işlemden **önce**, `01_` işlemden **sonra** çalıştırılır. Hiçbir şeyi değiştirmez. |

## Adım adım

1. **Supabase'e girin** → projenizi seçin → sol menüden **SQL Editor** → **New query**.
2. **Ön kontrolü çalıştırın:** `KONTROL_SQL/00_ONCE_kontrol.sql` dosyasının tamamını yapıştırıp **Run** edin.
   Tek satırlık bir sonuç çıkar. Şu alanlara bakın:
   - `m17_tablo`, `m18_yumusak_silme`, `m19_presence`, `m19_70sn`, `m20_yonetim`, `m20_cezalar`, `m20_list_alanlari`
   - `m21_anon_coin_acigi`, `m21_anon_audit_acigi`, `anon_cagirabildigi_fonksiyon_sayisi`
   Değerlerin anlamı `CALISTIRMA_SIRASI.md` dosyasında yazılı.
3. **Koşullu dosyalar (yalnız gerekiyorsa):**
   - `m17_tablo = false` ise → `KOSULLU_SQL/20261217_general_chat.sql` çalıştırın.
   - `m18_yumusak_silme = false` ise → `KOSULLU_SQL/20261218_general_chat_soft_delete.sql` çalıştırın.
   - `m19_presence = false` veya `m19_70sn = false` ise → `KOSULLU_SQL/20261219_general_chat_presence.sql` çalıştırın.
   Hepsi `true` ise bu adımı **tamamen atlayın**.
4. **Zorunlu dosyaları çalıştırın (sırayla, her biri ayrı bir query):**
   - `GEREKLI_SQL/01_20261220_general_chat_moderation.sql`
   - `GEREKLI_SQL/02_20261221_security_function_grants.sql`
   Her birinde dosyanın tamamını yapıştırıp **Run** edin; "Success" mesajını bekleyin.
5. **Son kontrolü çalıştırın:** `KONTROL_SQL/01_SONRA_dogrulama.sql` dosyasını yapıştırıp **Run** edin.
   Sonuçlarda tüm `true` değerleri ve `anon_cagirabildigi_fonksiyon_sayisi = 0` görünmelidir; `sorunlar` listesi boş olmalı.
6. **Uygulamada deneyin (girişli hesaplarla):**
   - Admin hesabıyla Genel Sohbet → "Çevrimiçi" listesi → bir normal kullanıcının `⋯` menüsü → 15 dk sustur → kullanıcı okuyabilir ama yazamaz, kalan süre görünür.
   - Aynı menüden yasakla → kullanıcı sohbete giremez, sebep ve kalan süre yazar.
   - Menüden kaldır → erişim anında geri gelir.
   - Moderatör hesabıyla: admin veya başka moderatörün satırında `⋯` menüsü **görünmemelidir**.
   - `KONTROL_SQL/01_SONRA_dogrulama.sql` sonucu `true` ise güvenlik yetkileri de tamamdır.

## Kesinlikle yapılmaması gerekenler

- **20261220 çalıştıktan sonra** `KOSULLU_SQL/` içindeki 20261217, 20261218, 20261219 dosyalarını **tekrar çalıştırmayın** (eski ve daha zayıf sürümleri geri yazar). Bu dosyalar yalnız yukarıdaki 3. adımda, ön kontrol "eksik" derse çalıştırılır.
- Bu pakette olmayan eski migration'ları (20261212–20261214 arası 34 dosya, `20261216_store_v4_stage2.sql`, `20261217_store_v4_stage3.sql`) **tekrar çalıştırmayın**; onlar canlı veritabanının tabanıdır.
- Bir dosyayı çalıştırırken yarıda kesmeyin; hata alırsanız hata metnini not edin ve o dosyayı olduğu gibi tekrar çalıştırmayı deneyin (dosyalar idempotenttir, veri silmez).

## Veri güvenliği notu

- `00_ONCE_kontrol.sql` ve `01_SONRA_dogrulama.sql` yalnızca `SELECT` çalıştırır; hiçbir veriyi değiştirmez.
- `01_20261220...sql`: yeni tablo/kolon/fonksiyon ekler; mevcut mesajları, coin/envanter/mağaza verilerini, diğer sohbetleri silmez veya değiştirmez.
- `02_20261221...sql`: yalnızca fonksiyon çalıştırma yetkilerini (GRANT/REVOKE) düzenler; tablo verisine dokunmaz.
