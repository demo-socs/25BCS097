# HearMore Android Release Signing Setup

1. Generate an upload keystore (outside the Git repository, or in a gitignored path):
   ```powershell
   keytool -genkey -v -keystore C:\secure\hearmore-upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Copy `key.properties.example` to `key.properties` inside `Source-Code/android/` and fill in your credentials (`key.properties`, `*.jks`, and `*.keystore` are gitignored).
3. Build and verify the signed release APK from `Source-Code/`:
   ```powershell
   flutter pub get
   flutter analyze
   flutter test
   flutter build apk --release
   ```
4. Output APK path:
   `Source-Code/build/app/outputs/flutter-apk/app-release.apk`
   Copy to `apk/hearmore-1.0.0.apk` if desired.
5. Verify the APK signature using `apksigner`:
   ```powershell
   apksigner verify --print-certs build\app\outputs\flutter-apk\app-release.apk
   ```
