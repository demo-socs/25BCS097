# HearMore (`Source-Code`)

Flutter + native Android source code for **HearMore**, an accessible personal listening assistant.

## Structure
- `lib/core/` — Responsive layout breakpoints and container (`responsive.dart`)
- `lib/models/` — Audio profiles, listening modes, TV EQ profiles, Crowd profiles, Tone settings
- `lib/screens/` — Splash, Onboarding, Login/Register/Account, Dashboard, Listening, TV Mode, Crowd Mode, Hearing Screening, Audio Profiles, History, Settings
- `lib/services/` — Native audio capture & permission bridges, test tone service, DSP helpers, local offline stores
- `lib/theme/` — Blue-and-white Material 3 light/dark & high-contrast themes
- `lib/widgets/` — Reusable accessible components and screening results card
- `android/app/src/main/kotlin/.../` — `MainActivity.kt`, `AudioCaptureManager.kt`, `TestTonePlayer.kt`
- `test/` — 18 unit & widget test suites (43 tests)

## Commands
```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
