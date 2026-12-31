import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rainwater_calculator/services/test_tone_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';
import 'package:rainwater_calculator/widgets/screening_results_card.dart';

void main() {
  testWidgets('ScreeningResultsCard shows summary, responses, disclaimer, and retake action',
      (tester) async {
    var retaken = false;
    final now = DateTime.now();
    final summary = ScreeningSessionSummary([
      ScreeningResponse(
        ear: 'Left ear',
        frequencyHz: 500,
        heard: true,
        level: 0.45,
        responseTimeMs: 420,
        timestamp: now,
      ),
      ScreeningResponse(
        ear: 'Right ear',
        frequencyHz: 2000,
        heard: false,
        level: 0.45,
        responseTimeMs: 910,
        timestamp: now,
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ScreeningResultsCard(
              summary: summary,
              onRetake: () => retaken = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Results Summary'), findsOneWidget);
    expect(find.text('Screening Responses'), findsOneWidget);
    expect(find.text('Results are not a diagnosis'), findsOneWidget);
    expect(find.text('Left ear · 500 Hz'), findsOneWidget);
    expect(find.text('Right ear · 2 kHz'), findsOneWidget);
    expect(find.text('Heard'), findsOneWidget);
    expect(find.text('Missed'), findsOneWidget);

    await tester.ensureVisible(find.text('Retake screening'));
    await tester.tap(find.text('Retake screening'));
    expect(retaken, isTrue);
  });
}
