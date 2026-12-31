import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rainwater_calculator/screens/onboarding_screen.dart';
import 'package:rainwater_calculator/screens/splash_screen.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

void main() {
  testWidgets('SplashScreen displays branding and triggers callback', (tester) async {
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SplashScreen(
          duration: const Duration(milliseconds: 200),
          onFinished: () => finished = true,
        ),
      ),
    );

    expect(find.text('HearMore'), findsOneWidget);
    expect(find.text('Clearer sound. Calmer focus.'), findsOneWidget);
    expect(finished, isFalse);

    await tester.pump(const Duration(milliseconds: 250));
    expect(finished, isTrue);
  });

  testWidgets('OnboardingScreen navigates through all three pages', (tester) async {
    var completed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: OnboardingScreen(onComplete: () => completed = true),
      ),
    );

    // Page 1: Amplification
    expect(find.text('Hear voices with clarity'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Page 2: Noise Reduction
    expect(find.text('Quiet the background noise'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Page 3: Listening Modes
    expect(find.text('Presets for every moment'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    expect(completed, isTrue);
  });
}
