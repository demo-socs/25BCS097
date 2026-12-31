import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/models/tv_audio_profile.dart';
import 'package:rainwater_calculator/screens/tv_mode_screen.dart';
import 'package:rainwater_calculator/services/audio_capture_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

class _FakeTvCaptureService extends AudioCaptureService {
  final _controller = StreamController<AudioCaptureEvent>.broadcast();
  String? lastMode;
  double? lastAmplification;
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
    lastAmplification = amplification;
    lastNoiseReduction = noiseReduction;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('TvAudioProfiles.dialogue configures 5 bands focused on TV speech', () {
    const dialogue = TvAudioProfiles.dialogue;
    expect(dialogue.bands.length, 5);
    expect(dialogue.speechFocus, isTrue);
    expect(dialogue.limiterEnabled, isTrue);
    expect(dialogue.bands[3].gainDb, greaterThan(dialogue.bands[0].gainDb));
  });

  testWidgets('TvModeScreen switches presets, shows input sources, and applies profile', (tester) async {
    final capture = _FakeTvCaptureService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: TvModeScreen(captureService: capture),
      ),
    );

    expect(find.text('5-Band Equalizer'), findsOneWidget);
    expect(find.text('Supported Audio Input Sources'), findsOneWidget);
    expect(find.text('Device microphone (TV speakers)'), findsOneWidget);
    expect(find.text('Direct HDMI ARC / Optical cable'), findsOneWidget);

    await tester.tap(find.text('Night'));
    await tester.pump();
    await tester.tap(find.text('Apply TV Profile'));
    await tester.pump();

    expect(capture.lastMode, 'TV · Night');
    expect(capture.lastAmplification, closeTo(TvAudioProfiles.night.amplification, 0.001));
    expect(capture.lastNoiseReduction, closeTo(TvAudioProfiles.night.noiseReduction, 0.001));
  });
}
