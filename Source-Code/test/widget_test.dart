import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App shell renders 5-tab navigation and supports back navigation', (tester) async {
    await tester.pumpWidget(const RainWaterApp(skipIntro: true));
    await tester.pumpAndSettle();

    // Dashboard & bottom/rail destinations
    expect(find.text('HearMore'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Listening'), findsOneWidget);
    expect(find.text('Hearing Test'), findsOneWidget);
    expect(find.text('Profile'), findsWidgets);
    expect(find.text('Settings'), findsWidgets);

    // Navigate to Settings via NavigationBar / NavigationRail destination (first match)
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);

    // Back button returns to Home
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Quick Status'), findsOneWidget);

    // Navigate to Hearing Test and back
    await tester.tap(find.text('Hearing Test'));
    await tester.pumpAndSettle();
    expect(find.text('Preliminary Hearing Screening'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Quick Status'), findsOneWidget);
  });
}
