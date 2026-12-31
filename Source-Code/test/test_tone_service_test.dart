import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/screens/hearing_test_screen.dart';
import 'package:rainwater_calculator/services/test_tone_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

class _FakeTestToneService extends TestToneService {
  int playCount = 0;
  int stopCount = 0;
  int? lastFrequencyHz;
  String? lastEar;

  @override
  Future<void> playTone({
    required int frequencyHz,
    required String ear,
    required double level,
    int durationMs = ScreeningSafeLimits.defaultDurationMs,
  }) async {
    playCount++;
    lastFrequencyHz = frequencyHz;
    lastEar = ear;
  }

  @override
  Future<void> stopTone() async {
    stopCount++;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ScreeningSafeLimits clamps tone level and duration safely', () {
    expect(ScreeningSafeLimits.clampLevel(0.0), ScreeningSafeLimits.minLevel);
    expect(ScreeningSafeLimits.clampLevel(5.0), ScreeningSafeLimits.maxLevel);
    expect(ScreeningSafeLimits.clampDurationMs(50), ScreeningSafeLimits.minDurationMs);
    expect(ScreeningSafeLimits.clampDurationMs(10000), ScreeningSafeLimits.maxDurationMs);
  });

  test('ScreeningSessionSummary aggregates responses and states uncalibrated disclaimer', () {
    final now = DateTime.now();
    final summary = ScreeningSessionSummary([
      ScreeningResponse(
        ear: 'Left ear',
        frequencyHz: 500,
        heard: true,
        level: 0.45,
        responseTimeMs: 400,
        timestamp: now,
      ),
      ScreeningResponse(
        ear: 'Right ear',
        frequencyHz: 1000,
        heard: false,
        level: 0.45,
        responseTimeMs: 800,
        timestamp: now,
      ),
    ]);

    expect(summary.totalPrompts, 2);
    expect(summary.heardCount, 1);
    expect(summary.missedCount, 1);
    expect(summary.leftEarHeard, 1);
    expect(summary.rightEarHeard, 0);
    expect(summary.averageResponseTimeMs, 600);
    expect(summary.disclaimer, contains('Uncalibrated'));
  });

  testWidgets('HearingTestScreen plays tone on start, stops on pause, and tracks responses',
      (tester) async {
    final tone = _FakeTestToneService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HearingTestScreen(testToneService: tone),
      ),
    );

    expect(find.text('Not clinically calibrated'), findsOneWidget);
    expect(tone.playCount, 0);

    await tester.ensureVisible(find.text('Start'));
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(tone.playCount, 1);
    expect(tone.lastEar, 'Left ear');
    expect(tone.lastFrequencyHz, 500);

    await tester.ensureVisible(find.text('Pause'));
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(tone.stopCount, greaterThanOrEqualTo(1));

    await tester.ensureVisible(find.text('Resume'));
    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(tone.playCount, 2);

    await tester.ensureVisible(find.text('Stop'));
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('Ready'), findsOneWidget);
  });
}
