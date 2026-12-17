# Çalıştırma Sırası ve Koşullar

## Tek bakışta sıra

| Adım | Dosya | Koşul | Not |
|---|---|---|---|
| 0 | `KONTROL_SQL/00_ONCE_kontrol.sql` | **Her zaman, ilk önce** | Salt okunur. Hiçbir şeyi değiştirmez. |
| 1 | `KOSULLU_SQL/20261217_general_chat.sql` | Yalnız `m17_tablo = false` | Genel Sohbet tablosu + ilk RPC'ler. Uygulandıysa ATLA. |
| 2 | `KOSULLU_SQL/20261218_general_chat_soft_delete.sql` | Yalnız `m18_yumusak_silme = false` | Yumuşak silme + silen rolü. Uygulandıysa ATLA. |
| 3 | `KOSULLU_SQL/20261219_general_chat_presence.sql` | Yalnız `m19_presence = false` veya `m19_70sn = false` | Çevrimiçi katılımcılar (70 sn eşik). Uygulandıysa ATLA. |
| 4 | `GEREKLI_SQL/01_20261220_general_chat_moderation.sql` | **Her zaman** (1–3'ten sonra) | Katılımcı menüsü: uzaklaştır / sustur / yasakla / kaldır. Idempotent, veri silmez. |
| 5 | `GEREKLI_SQL/02_20261221_security_function_grants.sql` | **Her zaman** (4'ten önce veya sonra olabilir) | PUBLIC/anon fonksiyon yetkileri + coin ödeme ve audit_log açığı. Veri değiştirmez. Idempotent. |
| 6 | `KONTROL_SQL/01_SONRA_dogrulama.sql` | **Her zaman, en son** | Salt okunur. Tüm satırlar `true`, `sorunlar` boş olmalı. |

## Ön kontrol sonucu nasıl okunur

`00_ONCE_kontrol.sql` tek satır döndürür:

| Alan | `true` ise | `false` ise |
|---|---|---|
| `m17_tablo` | 20261217 uygulanmış → atla | 20261217'yi çalıştır |
| `m18_yumusak_silme` | 20261218 uygulanmış → atla | 20261218'i çalıştır |
| `m19_presence` / `m19_70sn` | 20261219 uygulanmış (70 sn) → atla | 20261219'u çalıştır |
| `m20_yonetim` / `m20_cezalar` | 20261220 uygulanmış | 20261220'yi çalıştır (zaten zorunlu adım) |
| `m20_list_alanlari` | 20261220 list/tick sürümleri canlı | 20261220 eksik/yarım → 4. adımı çalıştır |
| `m21_anon_coin_acigi` | **AÇIK VAR:** anon coin yazabiliyor → 02_20261221'i hemen çalıştır | Kapalı |
| `m21_anon_audit_acigi` | **AÇIK VAR:** anon audit_log yazabiliyor → 02_20261221'i hemen çalıştır | Kapalı |
| `anon_cagirabildigi_fonksiyon_sayisi` | `0` ise 20261221 çalışmış; `>0` ise 02_20261221'i çalıştır | — |

`m21_*` alanı `null` ise ilgili fonksiyon repodaki tanımıyla canlıda yok demektir; bu durumu not edip `02_20261221`'i yine de çalıştırın (varsa kapatır, yoksa atlar).

## Sonraki doğrulamada beklenen sonuçlar (`01_SONRA_dogrulama.sql`)

- `m20_yonetim = true`, `m20_cezalar = true`, `m20_list_alanlari = true`
- `m21_anon_coin_acigi = false`, `m21_anon_audit_acigi = false`, `m21_auth_coin_acigi = false`, `m21_auth_audit_acigi = false`
- `anon_cagirabildigi_fonksiyon_sayisi = 0`
- `rls_messages = true`, `rls_presence = true`, `rls_sanctions = true`
- `realtime_* = true` (üç tablo da `supabase_realtime` yayınında)
- `sorunlar` listesi boş

## ÇALIŞTIRILMAMASI GEREKENLER (pakette yok, bilinçli)

| Migration | Neden çalıştırılmaz |
|---|---|
| `20261212_*` – `20261214_*` (34 dosya: focus/social, rooms/DM, chatban, coin, moderasyon, virtual classroom, düzeltmeler) | Canlı veritabanının mevcut tabanı. Uygulama bu şemayla çalışıyor; tekrar gerekmez. |
| `20261216_store_v4_stage2.sql` | Mağaza v4 Aşama 2 daha önce uygulandı. |
| `20261217_store_v4_stage3.sql` | Mağaza v4 Aşama 3 daha önce uygulandı (Stage 2'ye bağımlı). |
| `20261217_general_chat.sql`, `20261218_general_chat_soft_delete.sql`, `20261219_general_chat_presence.sql` | Bunlar yalnız `KOSULLU_SQL/` altında ve yalnız ön kontrol eksik derse çalıştırılır. **20261220'den sonra tekrar çalıştırılırsa** yumuşak silmeyi, yasak kontrolünü ve susturma/yasak alanlarını geri alır (bozar). |

## Paket dışında çalıştırmanız gereken başka SQL yoktur.
