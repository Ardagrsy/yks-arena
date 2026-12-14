# YKS ARENA — Android & iOS Mağaza Yayın Rehberi

## Uygulama Kimliği
- **Uygulama Adı:** YKS ARENA
- **Paket Kimliği (Bundle ID / Application ID):** `com.yksarena.app`
- **Teknoloji:** Capacitor 7 (mevcut HTML5 / CSS3 / JS + Supabase altyapısını birebir korur)
- **Hedef Sürüm:** `1.0.0` (Android `versionCode: 1`, `compileSdk/targetSdk: 35`, `minSdk: 23`)

---

## 1. Web Paketini Güncelleme & Native Senkronizasyon
Herhangi bir arayüz güncellemesi yaptığında `www/` paketini ve Android/iOS projelerini senkronize etmek için:
```bash
npm run mobile:sync
```

---

## 2. Android (APK & Google Play AAB)
1. Google Play yükleme anahtarı oluşturun (yalnızca ilk kez):
   ```bash
   keytool -genkey -v -keystore android/yks-arena-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias yksarena
   ```
2. `android/keystore.properties.example` dosyasını `android/keystore.properties` olarak kopyalayıp kendi şifrelerinizi yazın.
3. **Test APK** almak için:
   ```bash
   cd android && ./gradlew assembleDebug
   # Çıktı: android/app/build/outputs/apk/debug/app-debug.apk
   ```
4. **Google Play Store (AAB)** paketi üretmek için:
   ```bash
   cd android && ./gradlew bundleRelease
   # Çıktı: android/app/build/outputs/bundle/release/app-release.aab
   ```
   Veya `npm run mobile:android` komutuyla projeyi Android Studio'da açıp **Build > Generate Signed Bundle / APK** menüsünü kullanabilirsiniz.

### Google Play Kontrol Listesi
- `targetSdkVersion = 35` ayarlandı.
- Kamera donanımı zorunlu tutulmadı (`required="false"`), böylece kamerasız tabletler de desteklenir.
- Tüm runtime izinleri (`CAMERA`, `READ_MEDIA_IMAGES`, `POST_NOTIFICATIONS`) tanımlandı.
- Deep link (`com.yksarena.app://auth-callback`) şifre sıfırlama akışı için Supabase Auth Redirect URL listesine eklenmelidir:
  Supabase Dashboard → **Authentication → URL Configuration → Redirect URLs** içine `com.yksarena.app://auth-callback` ekleyin.

---

## 3. iOS (Xcode & App Store Connect)
iOS derlemesi macOS ve Xcode gerektirir:
1. macOS üzerinde CocoaPods bağımlılıklarını yükleyin:
   ```bash
   cd ios/App && pod install
   ```
2. Projeyi Xcode ile açın:
   ```bash
   npm run mobile:ios
   ```
3. Xcode → **Signing & Capabilities** sekmesinden Apple Developer Team seçin (`Bundle Identifier: com.yksarena.app`).
4. **Product > Archive** ile arşiv alıp **Distribute App → App Store Connect** üzerinden yükleyin.

### App Store Kontrol Listesi
- `Info.plist` içinde Türkçe `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription` açıklamaları eklendi.
- `ITSAppUsesNonExemptEncryption = false` ayarlandı.
- `AppIcon` (1024×1024) ve `Splash` görselleri eklendi.
- Bildirim ve Push için Apple Developer hesabınızda Push Notifications yetkisini aktifleştirebilirsiniz.
