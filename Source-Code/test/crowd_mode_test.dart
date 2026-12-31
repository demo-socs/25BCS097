import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/models/crowd_mode_profile.dart';
import 'package:rainwater_calculator/screens/crowd_mode_screen.dart';
import 'package:rainwater_calculator/services/audio_capture_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

class _FakeCrowdCaptureService extends AudioCaptureService {
  final _controller = StreamController<AudioCaptureEvent>.broadcast();
  String? lastMode;
  bool? lastSpeechFocus;
  double? lastNoiseReduction;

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
    lastMode = mode;
    lastSpeechFocus = speechFocus;
    lastNoiseReduction = noiseReduction;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('CrowdModeProfiles enable strong noise suppression and speech focus', () {
    for (final preset in CrowdModeProfiles.all) {
      expect(preset.speechFocus, isTrue);
      expect(preset.limiterEnabled, isTrue);
      expect(preset.noiseReduction, greaterThanOrEqualTo(0.80));
    }
  });

  testWidgets('CrowdModeScreen switches preset and applies settings to audio engine', (tester) async {
    final capture = _FakeCrowdCaptureService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CrowdModeScreen(captureService: capture),
      ),
    );

    expect(find.text('Speech-Focused Settings'), findsOneWidget);
    expect(find.text('Crowd noise suppression'), findsOneWidget);

    await tester.tap(find.text('Street'));
    await tester.pump();
    await tester.tap(find.text('Apply Crowd Profile'));
    await tester.pump();

    expect(capture.lastMode, 'Crowd · Street');
    expect(capture.lastSpeechFocus, isTrue);
    expect(capture.lastNoiseReduction, greaterThan(0.80));
  });
}
