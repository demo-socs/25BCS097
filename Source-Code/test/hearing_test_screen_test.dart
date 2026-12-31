import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/screens/hearing_test_screen.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('HearingTestScreen shows instructions, progress, and start/pause/stop controls',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const HearingTestScreen(),
      ),
    );

    expect(find.text('Preliminary Hearing Screening'), findsOneWidget);
    expect(find.text('Instructions'), findsOneWidget);
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);

    await tester.ensureVisible(find.text('Start'));
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);

    await tester.ensureVisible(find.text('I heard it'));
    await tester.tap(find.text('I heard it'));
    await tester.pump();
    expect(find.textContaining('Step 2 of 8'), findsOneWidget);

    await tester.ensureVisible(find.text('Pause'));
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);

    await tester.ensureVisible(find.text('Stop'));
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('Ready'), findsOneWidget);
    expect(find.textContaining('Step 1 of 8'), findsOneWidget);
  });
}
