import 'package:flutter_test/flutter_test.dart';

import 'package:rainwater_calculator/app.dart';

void main() {
  testWidgets('App shell renders dashboard shortcuts and navigation', (tester) async {
    await tester.pumpWidget(const RainWaterApp(skipIntro: true));
    expect(find.text('HearMore'), findsOneWidget);
    expect(find.text('Start Listening'), findsWidgets);
    expect(find.text('Hearing Screening'), findsOneWidget);
    expect(find.text('Listening Modes'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Calculate'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Guide'), findsOneWidget);
  });
}
