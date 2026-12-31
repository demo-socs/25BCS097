import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rainwater_calculator/screens/listening_screen.dart';
import 'package:rainwater_calculator/services/microphone_permission_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

class _FakePermissionService extends MicrophonePermissionService {
  _FakePermissionService(this.nextStatus);

  MicrophonePermissionStatus nextStatus;
  int requestCount = 0;
  bool openedSettings = false;

  @override
  Future<MicrophonePermissionStatus> checkPermission() async => nextStatus;

  @override
  Future<MicrophonePermissionStatus> requestPermission() async {
    requestCount++;
    return nextStatus;
  }

  @override
  Future<void> openAppSettings() async {
    openedSettings = true;
  }
}

void main() {
  testWidgets('Does not request microphone permission without user action', (tester) async {
    final service = _FakePermissionService(MicrophonePermissionStatus.granted);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(permissionService: service),
      ),
    );

    expect(service.requestCount, 0);
    expect(find.text('Ready to listen'), findsOneWidget);
  });

  testWidgets('Explains access and starts listening only when granted', (tester) async {
    final service = _FakePermissionService(MicrophonePermissionStatus.granted);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(permissionService: service),
      ),
    );

    await tester.tap(find.text('Start Listening'));
    await tester.pumpAndSettle();
    expect(find.text('Microphone access needed'), findsOneWidget);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(service.requestCount, 0);
    expect(find.text('Ready to listen'), findsOneWidget);

    await tester.tap(find.text('Start Listening'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(service.requestCount, 1);
    expect(find.text('Audio assist is on'), findsOneWidget);
  });

  testWidgets('Handles denied and permanently denied permissions safely', (tester) async {
    final service = _FakePermissionService(MicrophonePermissionStatus.denied);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(permissionService: service),
      ),
    );

    await tester.tap(find.text('Start Listening'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Microphone permission denied'), findsOneWidget);
    expect(find.text('Ready to listen'), findsOneWidget);

    service.nextStatus = MicrophonePermissionStatus.permanentlyDenied;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Microphone access is disabled'), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);
    expect(find.text('Ready to listen'), findsOneWidget);

    await tester.tap(find.text('Open Settings'));
    expect(service.openedSettings, isTrue);
  });
}
