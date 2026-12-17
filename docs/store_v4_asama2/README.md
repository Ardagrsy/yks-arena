# Mağaza v4 Aşama 2 — Okuma Parçaları

Bu klasördeki dosyalar, SQL çalıştırılmadan önce hazırlanan
`docs/store_v4_asama2_analiz.md` dosyasının okumayı kolaylaştırmak için
bölünmüş kopyalarıdır. Ana analiz dosyası ve
`supabase/migrations/20261216_store_v4_stage2.sql` değiştirilmedi.

## Sıra
1. `00_ozet_ve_arama.md` — arama sonucu, eksik dosyalar, ön kontrol
2. `01_ozellik_a_b.md` — kuşanma (8 yuva) + ücretsiz ödül
3. `02_ozellik_c.md` — fotoğraflı profil arka planı
4. `03_ozellik_d_e.md` — admin satın alma arama + iptal/iade
5. `04_ozellik_f_korunanlar.md` — hediye/envanter kaldırma + korunan sistemler
6. `05_guvenlik_ve_acik_noktalar.md` — güvenlik kontrolleri + açık noktalar

## SQL parçaları
`supabase/drafts/store_v4_stage2_parcalar/` altındaki 7 dosya yalnızca
OKUMA içindir. Migration'ı çalıştırma zamanı geldiğinde tek parça dosya
`supabase/migrations/20261216_store_v4_stage2.sql` tek transaction olarak
kullanılmalıdır; parçaları ayrı ayrı çalıştırmak kısmi değişiklik bırakabilir.

Durum: hiçbir SQL çalıştırılmadı, commit/push/yayın yapılmadı.
