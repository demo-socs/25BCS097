import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/models/listening_mode.dart';
import 'package:rainwater_calculator/screens/listening_screen.dart';
import 'package:rainwater_calculator/services/audio_capture_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

class _RecordingCaptureService extends AudioCaptureService {
  final _controller = StreamController<AudioCaptureEvent>.broadcast();
  String? lastMode;
  bool? lastSpeechFocus;
  double? lastAmplification;
  double? lastNoiseReduction;

  @override
  Stream<AudioCaptureEvent> get events => _controller.stream;

  @override
  Future<AudioCaptureStartResult> start() async =>
      const AudioCaptureStartResult.ok(sampleRate: 48000);

  @override
  Future<void> stop() async {}

  @override
  Future<AudioOutputRoute> getOutputRoute() async => const AudioOutputRoute.unknown();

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
    lastSpeechFocus = speechFocus;
    lastMode = mode;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Conversation preset enables speech-focused amplification and strong noise reduction', () {
    const mode = ListeningModes.conversation;
    expect(mode.name, 'Conversation');
    expect(mode.speechFocus, isTrue);
    expect(mode.limiterEnabled, isTrue);
    expect(mode.amplification, greaterThan(ListeningModes.quiet.amplification));
    expect(mode.noiseReduction, greaterThan(ListeningModes.quiet.noiseReduction));
  });

  testWidgets('Selecting Conversation mode pushes speech-focused params to audio engine', (tester) async {
    final capture = _RecordingCaptureService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ListeningScreen(
          selectedMode: 'Quiet',
          captureService: capture,
        ),
      ),
    );

    await tester.ensureVisible(find.text('Conversation'));
    await tester.tap(find.text('Conversation'));
    await tester.pump();

    expect(capture.lastMode, 'Conversation');
    expect(capture.lastSpeechFocus, isTrue);
    expect(capture.lastAmplification, closeTo(ListeningModes.conversation.amplification, 0.001));
    expect(capture.lastNoiseReduction, closeTo(ListeningModes.conversation.noiseReduction, 0.001));
    expect(find.text('Conversation mode'), findsOneWidget);
  });
}
