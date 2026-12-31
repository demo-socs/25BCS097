import 'dart:math' as math;

/// Zero-buffering-delay adaptive noise suppressor tuned to preserve speech clarity.
///
/// Uses a fast-attack, slow-release envelope follower paired with an adaptive
/// noise-floor estimate so steady background hiss/hum is attenuated smoothly
/// without clipping consonants or word endings.
class AdaptiveNoiseSuppressor {
  AdaptiveNoiseSuppressor({
    this.sampleRate = 48000,
    double strength = 0.55,
  }) : _strength = strength.clamp(0.0, 1.0);

  final int sampleRate;
  double _strength;

  double _envelope = 0.0;
  double _noiseFloor = 0.008;
  double _smoothedGain = 1.0;
  double _prevSpeech = 0.0;

  double get strength => _strength;
  double get noiseFloor => _noiseFloor;
  double get currentGain => _smoothedGain;

  set strength(double value) {
    _strength = value.clamp(0.0, 1.0);
  }

  void reset() {
    _envelope = 0.0;
    _noiseFloor = 0.008;
    _smoothedGain = 1.0;
    _prevSpeech = 0.0;
  }

  /// Processes a single normalized sample in `[-1.0, 1.0]` with zero look-ahead
  /// latency (1 sample in, 1 sample out).
  double processSample(double sample) {
    if (_strength <= 0.01) {
      _smoothedGain = 1.0;
      _prevSpeech = sample;
      return sample;
    }

    final absVal = sample.abs();

    // Fast attack (~2 ms) catches speech transients; slow release (~70 ms) preserves tails.
    final attackCoeff = math.exp(-1.0 / (0.002 * sampleRate));
    final releaseCoeff = math.exp(-1.0 / (0.070 * sampleRate));
    final envCoeff = absVal > _envelope ? attackCoeff : releaseCoeff;
    _envelope = envCoeff * _envelope + (1.0 - envCoeff) * absVal;

    // Adaptive noise floor drifts slowly upward during steady sound and tracks quieter dips quickly.
    if (_envelope < _noiseFloor) {
      _noiseFloor = 0.995 * _noiseFloor + 0.005 * _envelope;
    } else {
      _noiseFloor = (0.99985 * _noiseFloor + 0.00015 * _envelope).clamp(0.001, 0.12);
    }

    final threshold = _noiseFloor * (1.8 + _strength * 2.2);
    final minGain = 1.0 - (_strength * 0.78); // Keeps a natural comfort floor (0.22–1.0).

    final double targetGain;
    if (_envelope >= threshold) {
      targetGain = 1.0;
    } else if (threshold > 0.0) {
      final ratio = (_envelope / threshold).clamp(0.0, 1.0);
      // Soft quadratic knee avoids abrupt pumping/chopping.
      targetGain = minGain + (1.0 - minGain) * (ratio * ratio);
    } else {
      targetGain = 1.0;
    }

    final gainSmooth = targetGain > _smoothedGain ? 0.25 : 0.03;
    _smoothedGain += (targetGain - _smoothedGain) * gainSmooth;

    // Subtle high-frequency presence tilt keeps speech consonants crisp.
    final presence = sample - _prevSpeech;
    _prevSpeech = sample;
    final clarityBoost = sample + (presence * (0.12 * _strength * _smoothedGain));

    return (clarityBoost * _smoothedGain).clamp(-1.0, 1.0);
  }
}
