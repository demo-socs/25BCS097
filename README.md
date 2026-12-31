# HearMore

> **App Name:** HearMore  
> **Platform:** Android (Flutter `3.50.4` / Dart `3.14.4`)  
> **Package ID:** `com.example.rainwater_calculator`  
> **Release APK:** `apk/hearmore-1.0.0.apk` (`52.77 MB`)  
> **Status:** Built & Verified (`flutter analyze`: 0 issues, `flutter test`: 43/43 passed)

---

## 1. Overview

**HearMore** is an accessible, offline-first personal listening assistant for Android. It helps users hear speech more clearly in everyday, TV, and noisy crowd environments using real-time microphone amplification, adaptive background noise suppression, 3-band tone shaping, custom audio profiles, and an uncalibrated preliminary hearing screening tool.

---

## 2. Key Parameters & Limits

| Parameter | Range / Value | Purpose |
|---|---|---|
| **Speech Amplification Gain** | `0.0 dB` to `+18.0 dB` (safe default `35%` / `+6.3 dB`) | Boosts speech clarity without harsh distortion |
| **Soft-Knee Limiter & Ceiling** | Knee at `0.72`, hard cap `0.94` (`~-0.5 dBFS`) | Prevents digital clipping and sudden loud spikes |
| **Adaptive Noise Suppression** | `0%` to `100%` (default `55%`), attack `~2 ms`, release `~70 ms` | Attenuates steady background noise while preserving consonants |
| **3-Band Tone EQ** | Bass (`~250 Hz`), Midrange, Treble (`~2.5 kHz`), `-6.0` to `+6.0 dB` | Real-time tonal shaping with saved presets (`Balanced`, `Voice Boost`, `Warm`, `Bright`) |
| **TV Mode 5-Band EQ** | `120 Hz`, `400 Hz`, `1 kHz`, `3 kHz`, `8 kHz` (`-6` to `+6 dB`) | Dialogue-focused television presets (`Dialogue`, `Balanced`, `Night`, `Cinema`) |
| **Crowd Mode Attenuation** | `80%–90%` noise suppression + ambient attenuation (`Café`, `Restaurant`, `Street`, `Transit`) | Reduces steady chatter and wind/traffic rumble |
| **Test Tone Safe Limits** | `250–8000 Hz`, duration `200–2500 ms`, amplitude cap `0.25` (`~-12 dBFS`) | Protects ears during uncalibrated preliminary screening |
| **Accessibility Targets** | Buttons `>= 52 dp`, icons `>= 48x48 dp`, cards `>= 56 dp`, Large Text `>= 1.2x` | Comfortable touch targets and readable scaling |

---

## 3. Sequence of Coding (Development Progression)

1. **Design System & Responsive Shell (`6e90312`):** Created the blue-and-white Material 3 color tokens, typography scale, spacing/radii, and responsive `NavigationBar` / `NavigationRail` layout.
2. **Splash & Onboarding (`7a9f844`):** Built the branded HearMore splash screen and 3-page onboarding explaining amplification, noise reduction, and listening modes.
3. **Authentication (`710c981`):** Added Login, Registration, and Account/Logout screens with input validation, per-user salted hashing, constant-time checks, and attempt rate limiting.
4. **Dashboard & 5-Tab Navigation (`d1180d8`, `825d918`):** Built the Home dashboard shortcuts and 5-tab navigation (`Home`, `Listening`, `Hearing Test`, `Profile`, `Settings`) with tab-history back navigation.
5. **Microphone Permission & Low-Latency Capture (`913f8ff`, `35e30ed`):** Added explicit permission rationale/denial handling and Android `AudioRecord` capture with lifecycle pause/release and `AudioFocus` handling.
6. **Earphone Routing & Feedback Guard (`4aa43e7`):** Added low-latency `AudioTrack` playback routed strictly to wired or supported Bluetooth earphones, muting immediately on disconnect.
7. **Real-Time DSP (`9a6bebd`, `23a8839`, `4a7e132`):** Implemented speech amplification with soft-knee clipping protection, zero-delay adaptive noise suppression + Android `NoiseSuppressor`, and Conversation Mode wiring.
8. **TV Mode, Crowd Mode & 3-Band EQ (`13b8b1c`, `ac85459`, `95b60df`):** Built dedicated TV (5-band EQ + input source guide) and Crowd modules, plus Bass/Midrange/Treble controls with persistent tone presets.
9. **Preliminary Hearing Screening (`b341d0e`, `4bd640b`, `094c427`):** Built screening instructions, Start/Pause/Resume/Stop controls, safe stereo `TestTonePlayer`, response tracking, results summary, retakes, and uncalibrated disclaimer.
10. **Profiles, Mode Persistence, Settings, History & Accessibility (`53bb32d`, `08a59a5`, `f2125f7`, `422a933`):** Added audio profile CRUD, per-mode saved engine settings, full Settings (Audio, Theme, Permissions, Privacy, Clear Location Data), metadata-only History, and Large Text / High Contrast / Semantics.
11. **Audit, Fixes, Release Config & APK Build (`3ea3101`, `62ac537`, `075896f`):** Fixed audio teardown race conditions, tightened capture buffer latency, resolved layout overflows, configured `key.properties` release signing, passed all 43 tests, and built `app-release.apk`.

---

## 4. Technical Aspects

- **Frontend (Flutter / Dart):** Material 3 UI (`lib/theme/app_theme.dart`), responsive breakpoints (`lib/core/responsive.dart`), reusable cards/tiles/grids (`lib/widgets/app_components.dart`), and modular screens & stores.
- **Native Android Audio Engine (`AudioCaptureManager.kt`, `TestTonePlayer.kt`, `MainActivity.kt`):**
  - Low-latency `AudioRecord` (`VOICE_RECOGNITION`, mono PCM 16-bit) paired with `AudioTrack` (`PERFORMANCE_MODE_LOW_LATENCY`, `USAGE_ASSISTANCE_ACCESSIBILITY`).
  - Real-time sample-by-sample DSP pipeline: ~180 Hz rumble HPF → zero-delay adaptive noise suppressor (+ hardware `NoiseSuppressor` when available) → 3-band EQ → dB gain → soft-knee limiter.
  - `AudioDeviceCallback` monitors wired/USB/Bluetooth (`A2DP`, `SCO`, `BLE_HEADSET`) outputs and mutes playback on disconnect to prevent acoustic feedback.
  - `MethodChannel` + `EventChannel` bridge for permissions, audio capture, live RMS metering, and stereo test tones.
- **Local Persistence:** Offline-first `SharedPreferences` stores for auth session, audio profiles, mode settings, tone presets, app/privacy settings, and metadata-only history.
- **Release & Signing:** Configured in `Source-Code/android/app/build.gradle.kts` to read gitignored `android/key.properties` when present, falling back to debug signing when absent.

---

## 5. End-User Aspects

- **Clarity & Accessibility:** High-readability blue-and-white palette, Light/Dark/System themes, **High Contrast** mode, **Large Text** (`>= 1.2x`), screen-reader `Semantics` labels, and large `48–56 dp` touch targets.
- **Safety & Privacy by Design:**
  - Never requests microphone access or captures audio without explicit user action and permission rationale.
  - Never saves raw audio or conversation content; History stores numeric session metadata and screening summaries only.
  - Dedicated **Clear location data** control in Privacy settings.
  - Screening clearly states it is **uncalibrated and not a medical diagnosis**.
  - Earphone-only playback prevents speaker-to-microphone howling.

---

## 6. Outcome

- **Static Analysis:** `flutter analyze` passed with **0 issues**.
- **Automated Tests:** `flutter test` passed **43/43 tests** across 18 test files (`accessibility_test`, `audio_profiles_test`, `auth_test`, `crowd_mode_test`, `hearing_test_screen_test`, `listening_mode_test`, `listening_permission_test`, `local_history_test`, `mode_settings_store_test`, `noise_suppressor_test`, `onboarding_test`, `screening_results_card_test`, `settings_screen_test`, `speech_amplifier_test`, `test_tone_service_test`, `tone_settings_test`, `tv_mode_test`, `widget_test`).
- **Release APK:** Built and verified with `apksigner` at `Source-Code/build/app/outputs/flutter-apk/app-release.apk` and copied to `apk/hearmore-1.0.0.apk` (`52.77 MB`, currently signed with Android debug fallback until `android/key.properties` is provided).
- **Pending Hardware Verification:** Real-device audio latency, microphone quality, and wired/Bluetooth earphone routing remain to be tested on a physical Android device with earphones attached.
