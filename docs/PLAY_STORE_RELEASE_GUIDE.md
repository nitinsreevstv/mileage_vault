# MileageVault — Build & Google Play Store Release Guide

## 1. Local Setup & Verification (5 Minutes)
1. Install Flutter SDK (3.24+) and Android Studio (Android SDK 35).
2. Unzip this project and bootstrap platform runners (preserves our hardened `android/app/build.gradle.kts` and `AndroidManifest.xml`):
   ```bash
   flutter create --platforms=android,ios --org com.mileagevault .
   flutter pub get
   flutter analyze
   flutter test
   ```
   > Note: When running `flutter create`, choose **No** if prompted to overwrite existing `lib/`, `test/`, `pubspec.yaml`, `AndroidManifest.xml`, or `build.gradle.kts`.

## 2. Generate Your Play Store Upload Keystore (One-Time)
```bash
keytool -genkey -v -keystore android/app/upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias mileagevault
```
Create `android/key.properties` (NEVER commit this file to Git):
```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=mileagevault
storeFile=upload-keystore.jks
```

## 3. Build Signed Release `.aab` (Play Store) & `.apk` (Direct Test)
```bash
# Google Play Store bundle
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab

# Direct-install Android APK for QA on your phone
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

## 4. Verify Anti-Malware & Offline Hardening
Run `aapt2` against the built APK to confirm `INTERNET` is completely absent:
```bash
aapt2 dump permissions build/app/outputs/flutter-apk/app-release.apk
```
Expected result: Zero `android.permission.INTERNET` and zero dangerous storage/location permissions.

## 5. Google Play Console Submission Checklist
- **Developer Account:** Register at `play.google.com/console` ($25 one-time fee).
- **Play App Signing:** Opt in when creating the app (Google secures your production signing key).
- **Privacy Policy URL:** Host `docs/PRIVACY_POLICY.html` free via GitHub Pages and paste the URL into Play Console.
- **Data Safety Form:** Select **"No, this app does not collect or share any user data"**.
- **App Category:** Auto & Vehicles (or Tools).
- **Content Rating (IARC):** Complete questionnaire -> Rating: **Everyone / 3+**.
- **Store Graphics Needed:**
  - App Icon: `512 × 512 px` PNG (Emerald/Slate vault + fuel gauge motif)
  - Feature Graphic: `1024 × 500 px` PNG
  - Phone Screenshots: 4–6 captures (Analytics Dashboard Dark/Light, Pump Meter Verifier, Service Bill Log, 1-Tap Backup)
- **Rollout Track:** Internal Testing -> Closed Testing (12 testers for 14 days if using a new personal developer account) -> Production.
