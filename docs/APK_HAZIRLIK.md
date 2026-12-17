# YKS ARENA — Android (APK) Hazırlığı

Bu belge APK üretimi için eklenen yapılandırmayı, derleme adımlarını ve **bu ortamda test edilemeyen** noktaları anlatır.

## Ne eklendi

| Dosya / klasör | Görev |
|---|---|
| `capacitor.config.json` | Capacitor ayarları: uygulama kimliği `com.yksarena.app`, ad `YKS ARENA`, web kökü `www`, koyu zemin `#050B14`, Android şeması `https`, SplashScreen / Keyboard / SystemBars eklenti ayarları. |
| `android/` | Capacitor 9 Android projesi (Gradle wrapper 9.8.2, AGP 9.4.1, `compileSdk`/`targetSdk` 37, `minSdk` 26, Java 21). Android Studio ile açılıp doğrudan derlenebilir. |
| `scripts/build-www.mjs` | `www/` web kökünü üretir: `index.html`, `manifest.webmanifest`, `sw.js`, `assets/`, `vendor/supabase.js`. |
| `manifest.webmanifest` | PWA manifesti: ad, `standalone`, `portrait`, `#050B14`, 192/512 ve 512 maskable simgeler. |
| `sw.js` | Service Worker: yalnızca aynı kaynaklı statik dosyalar; sayfa geçişleri ağ öncelikli (çevrimiçiyken eski sürüm gösterilmez); Supabase isteklerine hiç dokunmaz. |
| `assets/icons/` | Marka simgeleri: `icon.svg` (kaynak), `icon-maskable.svg`, `icon-foreground.svg`, `icon-background.svg`, `icon-round.svg` ve üretilmiş PNG'ler (192/512/maskable/apple-touch 180/favicon 32). |
| `assets/fonts/` | Montserrat (400–900, değişken) woff2 + `montserrat.css`. Google Fonts CDN bağımlılığı kaldırıldı; yazı tipi uygulamayla birlikte gelir. |
| `android/app/src/main/res/` | Gerçek uygulama simgeleri (mipmap mdpi→xxxhdpi, adaptive icon ön/arka katman), açılış ekranı (`drawable*/splash.png`), koyu temel tema (`styles.xml`, `colors.xml`). |
| `index.html` | Simge/manifest bağlantıları, yerel font bağlantısı, Android geri tuşu köprüsü ve service worker kaydı eklendi. |
| `server.js` | CSP güncellendi: `fonts.googleapis.com` / `fonts.gstatic.com` kaldırıldı; `font-src 'self' data:`, `worker-src 'self'`, `manifest-src 'self'`. |

Uygulama mantığına (sohbet, mağaza, düello, coin, moderasyon) dokunulmadı. Yeni JS kodu yalnızca
Capacitor (APK) içinde çalışan geri tuşu dinleyicisi ve tarayıcıda çalışan service worker kaydıdır;
ikisi de `try/catch` ile korunur ve ilgili ortam yoksa hiçbir şey yapmaz.

## Derleme

Gereksinimler: Node 22+ (bu proje Node 24 ile hazırlandı), JDK 21, Android SDK (API 37, build-tools).
Android Studio (güncel) bu ikisini birlikte getirir.

### Android Studio ile

1. Proje klasörünü açın (içinde `android/` bulunan kök klasör).
2. Bir kez `npm ci` ve `npm run cap:sync` çalıştırın (web varlıklarını `android/app/src/main/assets/public` altına kopyalar; `www/` üretilir). **`node_modules` olmadan Gradle, `@capacitor/*` eklentilerini bulamaz.**
3. Android Studio'da `android` klasörünü açın, Gradle eşitlemesini bekleyin.
4. `Build → Build App Bundle(s) / APK(s) → Build APK(s)` ile `debug` APK üretin
   (çıktı: `android/app/build/outputs/apk/debug/app-debug.apk`).

### Komut satırı ile

```bash
npm ci
npm run android:apk     # www üret + cap sync + ./gradlew assembleDebug
```

`assembleDebug` imzasız/debug anahtarlı bir APK üretir; cihaza kurulup test edilebilir ama mağazaya yüklenemez.
Mağaza (Play) için **kendi imza anahtarınızla** release build gerekir; bu depoda keystore **yoktur** ve oluşturulmadı:
`android/app/build.gradle` içine `signingConfigs` ekleyip `./gradlew bundleRelease` çalıştırmanız gerekir.

Her `index.html` / `assets/` değişikliğinden sonra APK'yı güncellemek için: `npm run cap:sync` (veya `npm run android:apk`).
Sürüm numarası: `android/app/build.gradle` → `versionCode` / `versionName`.

## Doğrulananlar (bu ortamda)

- `node --check`: `server.js`, `sw.js`, `scripts/build-www.mjs`, `scripts/gen_app_icons.cjs` temiz; `index.html` içindeki tüm satır içi scriptler + `main-src` sözdizimi geçerli.
- Sayfa önizlemede açıldı (390×844): giriş ekranı geliyor, hata kutusu yok.
- Yazı tipi yalnız yerelden yükleniyor (`document.fonts`: Montserrat 400–900 `loaded`); dış istek olarak yalnızca Supabase görüldü.
- `manifest.webmanifest` 200 / `application/manifest+json`; üç simge de 200.
- Service worker kaydoldu, etkinleşti, sayfayı kontrol ediyor; kabuk 10 dosya önbelleğe alındı. Çevrimdışıyken sayfa yenileme önbellekten açıldı (giriş ekranı, hata kutusu yok).
- `npm run cap:sync` (Capacitor 9) Java olmadan tamamlandı; `www/` ile `android/app/src/main/assets/public/` birebir aynı.
- Simge PNG'leri ölçü ve içerik olarak kontrol edildi (boyutlar şablonla aynı; round simgede köşeler şeffaf; foreground katmanda zemin şeffaf).

## Derleme sonucu (2026-12-17)

- Ortam proje dışına kuruldu (`~/.cache/freecode-deps`: Temurin JDK 21.0.13, Android SDK Platform 37.0, Build-Tools 37.0.0, Platform-Tools 37.0.3); Gradle 9.8.2 wrapper tarafından indirildi.
- `npm ci` → `npm run cap:sync` → `./gradlew assembleDebug` → **BUILD SUCCESSFUL** (146 görev).
- İlk derleme `color/ic_launcher_background` çift tanımıyla (`values/colors.xml` + `values/ic_launcher_background.xml`) durdu; `colors.xml` içindeki kopya kaldırıldı, değer yalnızca `ic_launcher_background.xml` içinde (`#140C38`).
- Çıktı: `android/app/build/outputs/apk/debug/app-debug.apk` (11,2 MB) → `teslimat/YKS_ARENA-1.0-debug.apk` ve `teslimat/YKS_ARENA_APK_DEBUG.zip`. `apksigner` v2 imzayı doğruladı (Android Debug sertifikası); `aapt2`: paket `com.yksarena.app`, 1.0 (1), minSdk 26, targetSdk 37.

## Doğrulanamayanlar (cihaz/araç gerektirir)

- **Cihazda/emülatörde çalıştırma yapılmadı** (bu ortamda emülatör/cihaz yok); aşağıdaki maddeler hâlâ açıktır.
- **Cihazda/emülatörde çalıştırma yapılmadı:** açılış ekranı, simge görünümü, durum çubuğu/çentik (edge-to-edge güvenli alan), klavye açılınca sayfanın yeniden boyutlanması, Android geri tuşu davranışı, WebView içinde Supabase oturumu, realtime ve dosya yüklemeleri.
- Klavye ayarı `native` (WebView sistem çubukları kadar küçültülür); Capacitor 9'un `SystemBars` eklentisi WebView 140+ ile `viewport-fit=cover` + `env(safe-area-inset-*)` desteğini kendisi yönetir. Gerçek cihazda özellikle sohbet giriş alanı ve alt menü kontrol edilmeli.
- Google Play yükleme kuralları (veri güvenliği formu, imzalama, hedef API zorunlulukları) bu belgenin kapsamı dışındadır.
- Web sitesi yayını (Publish) ayrı bir adımdır; service worker yalnızca üst pencerede ve https/localhost'ta kaydolur, önizleme iframe'lerinde devre dışıdır.

## Hızlı notlar

- Uygulama içi oturum WebView'in kendi deposunda (origin `https://localhost`) tutulur; tarayıcıdaki oturumdan bağımsızdır, ilk açılışta yeniden giriş gerekir.
- `capacitor.config.json` içinde `webContentsDebuggingEnabled: false`; cihazda WebView inceleme gerekirse geçici olarak `true` yapın.
- Simgeleri yeniden üretmek: `npm run icons:pwa` / `npm run icons:android` (Playwright + Chromium gerekir; üretilmiş PNG'ler repoda durur).
