import 'package:flutter_test/flutter_test.dart';

import 'package:rainwater_calculator/services/speech_amplifier.dart';

void main() {
  group('SpeechAmplifierDefaults', () {
    test('uses safe default gain and noise reduction levels', () {
      const defaults = SpeechAmplifierConfig.safeDefaults();
      expect(defaults.gainLevel, closeTo(0.35, 0.0001));
      expect(defaults.noiseReduction, closeTo(0.55, 0.0001));
      expect(defaults.limiterEnabled, isTrue);
      expect(defaults.gainDb, closeTo(6.3, 0.01));
      expect(defaults.linearGain, greaterThan(1.0));
      expect(defaults.linearGain, lessThan(3.0));
    });

    test('caps gain within safe 0 to 18 dB range', () {
      expect(SpeechAmplifierDefaults.gainDbFromSlider(-0.5), 0.0);
      expect(SpeechAmplifierDefaults.gainDbFromSlider(0.0), 0.0);
      expect(SpeechAmplifierDefaults.gainDbFromSlider(1.0), 18.0);
      expect(SpeechAmplifierDefaults.gainDbFromSlider(2.0), 18.0);
    });

    test('soft-knee limiter leaves quiet speech untouched and prevents clipping', () {
      expect(SpeechAmplifierDefaults.applySoftClip(0.3), closeTo(0.3, 0.0001));
      expect(SpeechAmplifierDefaults.applySoftClip(-0.5), closeTo(-0.5, 0.0001));

      final hotPositive = SpeechAmplifierDefaults.applySoftClip(4.0);
      final hotNegative = SpeechAmplifierDefaults.applySoftClip(-4.0);
      expect(hotPositive, lessThanOrEqualTo(SpeechAmplifierDefaults.hardCeiling));
      expect(hotNegative, greaterThanOrEqualTo(-SpeechAmplifierDefaults.hardCeiling));
      expect(hotPositive, greaterThan(SpeechAmplifierDefaults.softKneeThreshold));
      expect(hotNegative, lessThan(-SpeechAmplifierDefaults.softKneeThreshold));
    });
  });
}
