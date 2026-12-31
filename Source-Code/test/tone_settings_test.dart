import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/models/tone_settings.dart';
import 'package:rainwater_calculator/screens/listening_screen.dart';
import 'package:rainwater_calculator/services/audio_capture_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

class _FakeToneCaptureService extends AudioCaptureService {
  final _controller = StreamController<AudioCaptureEvent>.broadcast();
  double? lastBassDb;
  double? lastMidDb;
  double? lastTrebleDb;

  @override
  Stream<AudioCaptureEvent> get events => _controller.stream;

  @override
  Future<AudioCaptureStartResult> start() async =>
      const AudioCaptureStartResult.ok(sampleRate: 48000);

  @override
  Future<void> stop() async {}

  @override
  Future<AudioOutputRoute> getOutputRoute() async => const AudioOutputRoute.unknown();

  @override
  Future<void> updateProcessingParams({
    required double amplification,
    required double noiseReduction,
    bool limiterEnabled = true,
    bool speechFocus = true,
    String mode = 'Conversation',
    double bassDb = 0.0,
    double midDb = 0.0,
    double trebleDb = 0.0,
  }) async {
    lastBassDb = bassDb;
    lastMidDb = midDb;
    lastTrebleDb = trebleDb;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ToneSettings serializes and clamps values cleanly', () async {
    final original = TonePresets.voiceBoost;
    final restored = ToneSettings.fromJson(original.toJson());
    expect(restored.presetName, 'Voice Boost');
    expect(restored.bassDb, closeTo(-2.0, 0.001));
    expect(restored.midDb, closeTo(4.0, 0.001));
    expect(restored.trebleDb, closeTo(2.5, 0.001));

    final clamped = ToneSettings.fromJson({'bassDb': 20.0, 'midDb': -20.0, 'trebleDb': 2.0});
    expect(clamped.bassDb, ToneSettings.maxDb);
    expect(clamped.midDb, ToneSettings.minDb);
    expect(clamped.trebleDb, 2.0);
  });

  test('ToneSettingsStore saves and loads tone settings', () async {
    final store = ToneSettingsStore();
    await store.save(TonePresets.warm);
    final loaded = await store.load();
    expect(loaded.presetName, 'Warm');
    expect(loaded.bassDb, closeTo(3.0, 0.001));
  });

  testWidgets('ListeningScreen switches tone presets, pushes EQ dB, and saves', (tester) async {
    final capture = _FakeToneCaptureService();
    final store = ToneSettingsStore();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(
          captureService: capture,
          toneStore: store,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tone & Equalizer'), findsOneWidget);
    expect(find.text('Bass'), findsOneWidget);
    expect(find.text('Midrange'), findsOneWidget);
    expect(find.text('Treble'), findsOneWidget);

    await tester.ensureVisible(find.text('Voice Boost'));
    await tester.tap(find.text('Voice Boost'));
    await tester.pump();
    expect(capture.lastBassDb, closeTo(-2.0, 0.001));
    expect(capture.lastMidDb, closeTo(4.0, 0.001));
    expect(capture.lastTrebleDb, closeTo(2.5, 0.001));

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pump();
    final saved = await store.load();
    expect(saved.presetName, 'Voice Boost');
  });
}
