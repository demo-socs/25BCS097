import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/screens/listening_screen.dart';
import 'package:rainwater_calculator/services/audio_capture_service.dart';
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

class _FakeAudioCaptureService extends AudioCaptureService {
  _FakeAudioCaptureService({
    this.startResult = const AudioCaptureStartResult.ok(sampleRate: 48000),
  });

  final _controller = StreamController<AudioCaptureEvent>.broadcast();
  AudioCaptureStartResult startResult;
  AudioOutputRoute route = const AudioOutputRoute(
    connected: true,
    routeType: 'wired',
    label: 'Wired earphones connected',
  );
  int startCount = 0;
  int stopCount = 0;
  double? lastAmplification;
  double? lastNoiseReduction;

  @override
  Stream<AudioCaptureEvent> get events => _controller.stream;

  @override
  Future<AudioCaptureStartResult> start() async {
    startCount++;
    return startResult;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<AudioOutputRoute> getOutputRoute() async => route;

  @override
  Future<void> updateProcessingParams({
    required double amplification,
    required double noiseReduction,
    bool limiterEnabled = true,
    bool speechFocus = true,
    String mode = 'Conversation',
    double bassDb = 0.0,
    double midDb = 0.0,
    double trebleDb = 0.0,
  }) async {
    lastAmplification = amplification;
    lastNoiseReduction = noiseReduction;
  }

  void emit(AudioCaptureEvent event) => _controller.add(event);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Does not request microphone permission without user action', (tester) async {
    final service = _FakePermissionService(MicrophonePermissionStatus.granted);
    final capture = _FakeAudioCaptureService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(permissionService: service, captureService: capture),
      ),
    );

    expect(service.requestCount, 0);
    expect(capture.startCount, 0);
    expect(find.text('Ready to listen'), findsOneWidget);
  });

  testWidgets('Explains access and starts listening only when granted', (tester) async {
    final service = _FakePermissionService(MicrophonePermissionStatus.granted);
    final capture = _FakeAudioCaptureService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(permissionService: service, captureService: capture),
      ),
    );

    await tester.tap(find.text('Start Listening'));
    await tester.pumpAndSettle();
    expect(find.text('Microphone access needed'), findsOneWidget);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(service.requestCount, 0);
    expect(capture.startCount, 0);
    expect(find.text('Ready to listen'), findsOneWidget);

    await tester.tap(find.text('Start Listening'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(service.requestCount, 1);
    expect(capture.startCount, 1);
    expect(find.text('Audio assist is on'), findsOneWidget);
  });

  testWidgets('Handles denied and permanently denied permissions safely', (tester) async {
    final service = _FakePermissionService(MicrophonePermissionStatus.denied);
    final capture = _FakeAudioCaptureService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(permissionService: service, captureService: capture),
      ),
    );

    await tester.tap(find.text('Start Listening'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(capture.startCount, 0);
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

    await tester.ensureVisible(find.text('Open Settings'));
    await tester.tap(find.text('Open Settings'));
    expect(service.openedSettings, isTrue);
  });

  testWidgets('Handles capture start error and audio focus loss gracefully', (tester) async {
    final service = _FakePermissionService(MicrophonePermissionStatus.granted);
    final capture = _FakeAudioCaptureService(
      startResult: const AudioCaptureStartResult.fail('Audio focus denied.'),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(permissionService: service, captureService: capture),
      ),
    );

    await tester.tap(find.text('Start Listening'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Audio focus denied.'), findsOneWidget);
    expect(find.text('Ready to listen'), findsOneWidget);

    capture.startResult = const AudioCaptureStartResult.ok(sampleRate: 48000);
    await tester.tap(find.text('Start Listening'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Audio assist is on'), findsOneWidget);

    capture.emit(const AudioCaptureEvent.focus('lost'));
    capture.emit(const AudioCaptureEvent.state(AudioCaptureState.paused));
    await tester.pumpAndSettle();
    expect(find.text('Listening paused'), findsOneWidget);
    expect(
      find.text('Listening paused because another app took audio focus.'),
      findsOneWidget,
    );
  });

  testWidgets('Shows feedback prevention notice when earphones disconnect', (tester) async {
    final service = _FakePermissionService(MicrophonePermissionStatus.granted);
    final capture = _FakeAudioCaptureService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(permissionService: service, captureService: capture),
      ),
    );

    capture.emit(const AudioCaptureEvent.route(AudioOutputRoute.unknown()));
    capture.emit(const AudioCaptureEvent.focus('feedbackGuard'));
    await tester.pumpAndSettle();

    expect(find.text('No earphones connected'), findsOneWidget);
    expect(
      find.text('Earphones disconnected. Playback muted to prevent acoustic feedback.'),
      findsOneWidget,
    );
  });
}
