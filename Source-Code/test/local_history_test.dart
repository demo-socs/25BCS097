import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/screens/history_screen.dart';
import 'package:rainwater_calculator/services/local_history_store.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  test('LocalHistoryStore saves, loads, deletes, and clears metadata records', () async {
    final store = LocalHistoryStore();
    final now = DateTime.now();

    await store.addSession(
      ListeningSessionRecord(
        id: 's-1',
        mode: 'Conversation',
        durationSeconds: 95,
        amplification: 0.45,
        noiseReduction: 0.72,
        timestamp: now,
      ),
    );
    await store.addScreening(
      ScreeningHistoryRecord(
        id: 't-1',
        heardCount: 6,
        totalPrompts: 8,
        leftEarHeard: 3,
        rightEarHeard: 3,
        averageResponseTimeMs: 520,
        timestamp: now,
      ),
    );

    expect((await store.loadSessions()).length, 1);
    expect((await store.loadScreenings()).length, 1);

    await store.deleteSession('s-1');
    expect((await store.loadSessions()), isEmpty);

    await store.clearAll();
    expect((await store.loadScreenings()), isEmpty);
  });

  testWidgets('HistoryScreen shows privacy note, lists records, and allows deletion', (tester) async {
    final store = LocalHistoryStore();
    final now = DateTime.now();
    await store.addSession(
      ListeningSessionRecord(
        id: 's-1',
        mode: 'Conversation',
        durationSeconds: 65,
        amplification: 0.45,
        noiseReduction: 0.70,
        timestamp: now,
      ),
    );
    await store.addScreening(
      ScreeningHistoryRecord(
        id: 't-1',
        heardCount: 7,
        totalPrompts: 8,
        leftEarHeard: 4,
        rightEarHeard: 3,
        averageResponseTimeMs: 410,
        timestamp: now,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HistoryScreen(historyStore: store),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Metadata only. Conversations and audio are never saved.'), findsOneWidget);
    expect(find.text('Listening Sessions'), findsOneWidget);
    expect(find.text('Screening Summaries'), findsOneWidget);
    expect(find.text('Conversation · 1m 5s'), findsOneWidget);
    expect(find.text('Heard 7 of 8 prompts'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete session'));
    await tester.pumpAndSettle();
    expect(find.text('Conversation · 1m 5s'), findsNothing);

    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Clear all'));
    await tester.pumpAndSettle();
    expect(find.text('No saved history'), findsOneWidget);
  });
}
