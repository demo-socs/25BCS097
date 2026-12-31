import 'package:flutter/services.dart';

/// Strict safe playback limits for uncalibrated preliminary hearing screening.
abstract final class ScreeningSafeLimits {
  static const double minLevel = 0.1;
  static const double maxLevel = 0.85;
  static const double defaultLevel = 0.45;
  static const double maxAmplitudeCeiling = 0.25; // Matches native -12 dBFS cap
  static const int minDurationMs = 200;
  static const int maxDurationMs = 2500;
  static const int defaultDurationMs = 1200;

  static const String uncalibratedDisclaimer =
      'Uncalibrated preliminary screening only. Consumer phones and earphones are not '
      'clinically calibrated, so these responses cannot diagnose hearing loss.';

  static double clampLevel(double value) => value.clamp(minLevel, maxLevel);
  static int clampDurationMs(int value) => value.clamp(minDurationMs, maxDurationMs);
}

/// Recorded response for a single screening tone prompt.
class ScreeningResponse {
  const ScreeningResponse({
    required this.ear,
    required this.frequencyHz,
    required this.heard,
    required this.level,
    required this.responseTimeMs,
    required this.timestamp,
  });

  final String ear;
  final int frequencyHz;
  final bool heard;
  final double level;
  final int responseTimeMs;
  final DateTime timestamp;

  String get frequencyLabel =>
      frequencyHz >= 1000 ? '${frequencyHz ~/ 1000} kHz' : '$frequencyHz Hz';
}

/// Aggregated summary of a completed preliminary screening session.
class ScreeningSessionSummary {
  const ScreeningSessionSummary(this.responses);

  final List<ScreeningResponse> responses;

  int get totalPrompts => responses.length;
  int get heardCount => responses.where((r) => r.heard).length;
  int get missedCount => responses.where((r) => !r.heard).length;
  int get leftEarHeard =>
      responses.where((r) => r.ear.toLowerCase().contains('left') && r.heard).length;
  int get rightEarHeard =>
      responses.where((r) => r.ear.toLowerCase().contains('right') && r.heard).length;

  int get averageResponseTimeMs {
    if (responses.isEmpty) return 0;
    final sum = responses.fold<int>(0, (acc, r) => acc + r.responseTimeMs);
    return (sum / responses.length).round();
  }

  String get disclaimer => ScreeningSafeLimits.uncalibratedDisclaimer;
}

/// Plays short stereo test tones within safe hardware limits.
abstract class TestToneService {
  const TestToneService();

  Future<void> playTone({
    required int frequencyHz,
    required String ear,
    required double level,
    int durationMs = ScreeningSafeLimits.defaultDurationMs,
  });

  Future<void> stopTone();
}

class PlatformTestToneService extends TestToneService {
  const PlatformTestToneService();

  static const MethodChannel _channel =
      MethodChannel('com.example.rainwater_calculator/test_tone');

  @override
  Future<void> playTone({
    required int frequencyHz,
    required String ear,
    required double level,
    int durationMs = ScreeningSafeLimits.defaultDurationMs,
  }) async {
    try {
      await _channel.invokeMethod<void>('playTone', {
        'frequencyHz': frequencyHz.toDouble(),
        'ear': ear,
        'level': ScreeningSafeLimits.clampLevel(level),
        'durationMs': ScreeningSafeLimits.clampDurationMs(durationMs),
      });
    } on PlatformException {
      // Safe no-op when native player cannot initialize.
    } on MissingPluginException {
      // Safe no-op on platforms without the native handler.
    }
  }

  @override
  Future<void> stopTone() async {
    try {
      await _channel.invokeMethod<void>('stopTone');
    } on PlatformException {
      // Safe teardown no-op.
    } on MissingPluginException {
      // Safe teardown no-op.
    }
  }
}
