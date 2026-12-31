import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rainwater_calculator/models/audio_profile.dart';
import 'package:rainwater_calculator/screens/profiles_screen.dart';
import 'package:rainwater_calculator/services/audio_capture_service.dart';
import 'package:rainwater_calculator/theme/app_theme.dart';

class _FakeProfilesCaptureService extends AudioCaptureService {
  final _controller = StreamController<AudioCaptureEvent>.broadcast();
  String? lastMode;
  double? lastAmplification;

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
    lastMode = mode;
    lastAmplification = amplification;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AudioProfileStore creates, edits, selects, and deletes profiles', () async {
    final store = AudioProfileStore();
    final initial = await store.loadProfiles();
    expect(initial.length, greaterThanOrEqualTo(2));

    const custom = AudioProfile(
      id: 'p-1',
      name: 'Morning Walk',
      mode: 'Outdoor',
      amplification: 0.55,
      noiseReduction: 0.80,
      bassDb: -1.0,
      midDb: 2.0,
      trebleDb: 1.5,
    );
    await store.saveProfile(custom);
    await store.setActiveProfile('p-1');

    var profiles = await store.loadProfiles();
    expect(profiles.any((p) => p.name == 'Morning Walk'), isTrue);
    expect(await store.loadActiveProfileId(), 'p-1');

    await store.saveProfile(custom.copyWith(name: 'Evening Walk'));
    profiles = await store.loadProfiles();
    expect(profiles.any((p) => p.name == 'Evening Walk'), isTrue);

    await store.deleteProfile('p-1');
    profiles = await store.loadProfiles();
    expect(profiles.any((p) => p.id == 'p-1'), isFalse);
  });

  testWidgets('ProfilesScreen creates and selects a new profile', (tester) async {
    final store = AudioProfileStore();
    final capture = _FakeProfilesCaptureService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProfilesScreen(
          profileStore: store,
          captureService: capture,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Daily Conversation'), findsOneWidget);
    expect(find.text('TV Dialogue'), findsOneWidget);

    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Office Calls');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Office Calls'), findsOneWidget);
    expect(capture.lastMode, 'Conversation');
  });
}
