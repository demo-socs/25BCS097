import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/screens/settings_screen.dart';
import 'package:rainwater_calculator/services/app_settings_store.dart';
import 'package:rainwater_calculator/services/microphone_permission_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

class _FakeMicPermission extends MicrophonePermissionService {
  bool opened = false;

  @override
  Future<MicrophonePermissionStatus> checkPermission() async =>
      MicrophonePermissionStatus.granted;

  @override
  Future<MicrophonePermissionStatus> requestPermission() async =>
      MicrophonePermissionStatus.granted;

  @override
  Future<void> openAppSettings() async {
    opened = true;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppSettingsStore saves preferences and clears location data', () async {
    final store = AppSettingsStore();
    await store.save(const AppSettingsData(storedLocationCount: 3, shareDiagnostics: true));
    final cleared = await store.clearLocationData();
    expect(cleared.storedLocationCount, 0);
    expect(cleared.locationDataClearedAt, isNotNull);
  });

  testWidgets('SettingsScreen displays audio, theme, permission, privacy, app sections and clears location data',
      (tester) async {
    final store = AppSettingsStore();
    final mic = _FakeMicPermission();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SettingsScreen(
          themeMode: ThemeMode.system,
          onThemeModeChanged: (_) {},
          settingsStore: store,
          permissionService: mic,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Audio'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Permissions'), findsOneWidget);
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.text('App'), findsOneWidget);
    expect(find.text('Clear location data'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Clear location data'), 200);
    await tester.tap(find.text('Clear location data'));
    await tester.pumpAndSettle();
    expect(find.text('Clear location data?'), findsOneWidget);

    await tester.tap(find.text('Clear data'));
    await tester.pumpAndSettle();
    expect(find.text('Local location data cleared.'), findsOneWidget);
  });
}
