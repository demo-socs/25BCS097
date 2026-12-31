import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/models/crowd_mode_profile.dart';
import 'package:rainwater_calculator/models/tv_audio_profile.dart';
import 'package:rainwater_calculator/services/audio_capture_service.dart';
import 'package:rainwater_calculator/services/mode_settings_store.dart';

class _CapturingAudioService extends AudioCaptureService {
  final _controller = StreamController<AudioCaptureEvent>.broadcast();
  String? lastMode;
  double? lastAmplification;
  double? lastNoiseReduction;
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
    lastMode = mode;
    lastAmplification = amplification;
    lastNoiseReduction = noiseReduction;
    lastBassDb = bassDb;
    lastMidDb = midDb;
    lastTrebleDb = trebleDb;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ModeSettingsStore saves, restores, and applies Conversation, TV, and Crowd settings',
      () async {
    final store = ModeSettingsStore();
    final engine = _CapturingAudioService();

    // Conversation
    const conv = ModeEngineSettings(
      modeKey: 'conversation',
      presetName: 'Conversation',
      amplification: 0.52,
      noiseReduction: 0.78,
      bassDb: -1.0,
      midDb: 3.0,
      trebleDb: 2.0,
    );
    await store.save(conv);
    await store.restoreAndApply('conversation', engine);
    expect(engine.lastMode, 'Conversation');
    expect(engine.lastAmplification, closeTo(0.52, 0.001));
    expect(engine.lastMidDb, closeTo(3.0, 0.001));

    // TV
    final tv = ModeEngineSettings.fromTvProfile(TvAudioProfiles.night);
    await store.save(tv);
    await store.restoreAndApply('tv', engine);
    expect(engine.lastMode, 'TV · Night');
    expect(engine.lastBassDb, closeTo(TvAudioProfiles.night.bands[0].gainDb, 0.001));

    // Crowd
    final crowd = ModeEngineSettings.fromCrowdProfile(CrowdModeProfiles.transit);
    await store.save(crowd);
    await store.restoreAndApply('crowd', engine);
    expect(engine.lastMode, 'Crowd · Transit');
    expect(engine.lastNoiseReduction, closeTo(crowd.effectiveNoiseReduction, 0.001));
  });
}
