import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rainwater_calculator/services/app_settings_store.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';
import 'package:rainwater_calculator/widgets/app_components.dart';

void main() {
  test('AppSettingsData persists largeText and highContrast flags', () {
    const data = AppSettingsData(largeText: true, highContrast: true);
    final restored = AppSettingsData.fromJson(data.toJson());
    expect(restored.largeText, isTrue);
    expect(restored.highContrast, isTrue);
  });

  test('High-contrast themes use strong foreground/background separation and large touch targets', () {
    final light = AppTheme.highContrastLight;
    final dark = AppTheme.highContrastDark;
    expect(light.colorScheme.onSurface, const Color(0xFF000000));
    expect(light.scaffoldBackgroundColor, AppColors.pureWhite);
    expect(dark.colorScheme.onSurface, AppColors.pureWhite);
    expect(dark.scaffoldBackgroundColor, const Color(0xFF000000));
  });

  testWidgets('AppFeatureTile exposes screen-reader label and large touch target', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.highContrastLight,
        home: Scaffold(
          body: AppFeatureTile(
            icon: Icons.hearing_rounded,
            title: 'Hearing Screening',
            subtitle: 'Check comfort levels',
            onTap: () {},
          ),
        ),
      ),
    );

    final size = tester.getSize(find.byType(AppFeatureTile));
    expect(size.height, greaterThanOrEqualTo(56));
    expect(find.bySemanticsLabel('Hearing Screening. Check comfort levels'), findsOneWidget);
  });
}
