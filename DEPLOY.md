# Play Store & App Store Dağıtım Rehberi

## Paket / Bundle Bilgileri

- **Android Application ID:** `com.fatihipek.cuzdan`
- **iOS Bundle Identifier:** `com.fatihipek.cuzdan`
- **Versiyon:** `1.1.0+4` (pubspec.yaml)

---

## Temiz derleme ve release build

### 1. Temizlik (önerilir – paket/konfig değişikliklerinden sonra)

```bash
cd c:\proje\ButceTakip\flutter_application_1
flutter clean
```

Bu komut `build/` ve `.dart_tool/` çıktılarını siler. Sonrasında bağımlılıkları tekrar yüklemeniz gerekir.

### 2. Bağımlılıkları yeniden yükle

```bash
flutter pub get
```

### 3. Android release build (APK)

```bash
flutter build apk --release
```

Çıktı: `build/app/outputs/flutter-apk/app-release.apk`

**App Bundle (Play Store için önerilen):**

```bash
flutter build appbundle --release
```

Çıktı: `build/app/outputs/bundle/release/app-release.aab`

### 4. iOS release build

```bash
flutter build ios --release
```

Ardından Xcode’da `ios/Runner.xcworkspace` açıp **Product → Archive** ile arşiv alın; App Store Connect’e yükleyin.

---

## Özet komut sırası

```bash
flutter clean
flutter pub get
flutter build apk --release
# veya
flutter build appbundle --release
# iOS
flutter build ios --release
```

---

## Notlar

- **Android imzalama:** Release için kendi keystore’unuzu kullanmak isterseniz `android/app/build.gradle.kts` içinde `signingConfigs` ve `buildTypes.release.signingConfig` ayarlanmalıdır.
- **iOS:** Gerçek cihazda test veya App Store gönderimi için Xcode’da uygun takım (Team) ve provisioning profile seçili olmalıdır.
