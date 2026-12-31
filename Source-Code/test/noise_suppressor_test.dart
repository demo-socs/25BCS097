import 'package:flutter_test/flutter_test.dart';

import 'package:rainwater_calculator/services/noise_suppressor.dart';

void main() {
  group('AdaptiveNoiseSuppressor', () {
    test('bypasses audio transparently when strength is 0', () {
      final suppressor = AdaptiveNoiseSuppressor(strength: 0.0);
      expect(suppressor.processSample(0.25), closeTo(0.25, 0.0001));
      expect(suppressor.processSample(-0.4), closeTo(-0.4, 0.0001));
      expect(suppressor.currentGain, 1.0);
    });

    test('attenuates quiet background noise while preserving louder speech peaks', () {
      final suppressor = AdaptiveNoiseSuppressor(sampleRate: 16000, strength: 0.8);

      // Feed steady low-level background noise.
      var quietOutSum = 0.0;
      for (var i = 0; i < 1600; i++) {
        final noise = (i.isEven ? 0.004 : -0.004);
        quietOutSum += suppressor.processSample(noise).abs();
      }
      final quietAvg = quietOutSum / 1600;
      expect(quietAvg, lessThan(0.004));

      // Feed louder speech-like burst and confirm gain opens rapidly.
      var speechOutMax = 0.0;
      for (var i = 0; i < 400; i++) {
        final speech = (i % 10 < 5) ? 0.25 : -0.25;
        final out = suppressor.processSample(speech).abs();
        if (out > speechOutMax) speechOutMax = out;
      }
      expect(speechOutMax, greaterThan(0.18));
      expect(suppressor.currentGain, greaterThan(0.8));
    });

    test('reset restores default internal state', () {
      final suppressor = AdaptiveNoiseSuppressor(strength: 0.7);
      for (var i = 0; i < 500; i++) {
        suppressor.processSample(0.003);
      }
      suppressor.reset();
      expect(suppressor.currentGain, 1.0);
      expect(suppressor.noiseFloor, closeTo(0.008, 0.0001));
    });
  });
}
