import 'dart:math' as math;

/// Safe default parameters for real-time speech amplification.
abstract final class SpeechAmplifierDefaults {
  /// Gentle default gain slider position (35% ≈ +6.3 dB).
  static const double defaultGainLevel = 0.35;

  /// Balanced default noise-reduction slider position.
  static const double defaultNoiseReduction = 0.55;

  /// Maximum safe amplification in decibels.
  static const double maxGainDb = 18.0;

  /// Normalized threshold where soft-knee compression/clipping protection begins.
  static const double softKneeThreshold = 0.72;

  /// Hard normalized output ceiling (~ -0.5 dBFS) to prevent digital clipping.
  static const double hardCeiling = 0.94;

  /// Converts a normalized slider value (0.0–1.0) to decibels (0.0–18.0 dB).
  static double gainDbFromSlider(double sliderValue) {
    return sliderValue.clamp(0.0, 1.0) * maxGainDb;
  }

  /// Converts a normalized slider value (0.0–1.0) to linear gain multiplier.
  static double linearGainFromSlider(double sliderValue) {
    final db = gainDbFromSlider(sliderValue);
    return math.pow(10.0, db / 20.0).toDouble();
  }

  /// Smooth soft-knee limiter that prevents harsh digital clipping while keeping
  /// quiet speech natural and capping peaks strictly within [-hardCeiling, +hardCeiling].
  static double applySoftClip(double sample) {
    final absSample = sample.abs();
    if (absSample <= softKneeThreshold) {
      return sample;
    }

    final sign = sample.isNegative ? -1.0 : 1.0;
    final headroom = hardCeiling - softKneeThreshold;
    final excess = absSample - softKneeThreshold;
    // Smooth saturating curve: x / (1 + x)
    final compressed = softKneeThreshold + (headroom * (excess / (headroom + excess)));
    return (sign * compressed).clamp(-hardCeiling, hardCeiling);
  }
}

/// Immutable configuration snapshot for the real-time speech amplifier.
class SpeechAmplifierConfig {
  const SpeechAmplifierConfig({
    this.gainLevel = SpeechAmplifierDefaults.defaultGainLevel,
    this.noiseReduction = SpeechAmplifierDefaults.defaultNoiseReduction,
    this.limiterEnabled = true,
  });

  const SpeechAmplifierConfig.safeDefaults()
      : gainLevel = SpeechAmplifierDefaults.defaultGainLevel,
        noiseReduction = SpeechAmplifierDefaults.defaultNoiseReduction,
        limiterEnabled = true;

  final double gainLevel;
  final double noiseReduction;
  final bool limiterEnabled;

  double get gainDb => SpeechAmplifierDefaults.gainDbFromSlider(gainLevel);
  double get linearGain => SpeechAmplifierDefaults.linearGainFromSlider(gainLevel);

  SpeechAmplifierConfig copyWith({
    double? gainLevel,
    double? noiseReduction,
    bool? limiterEnabled,
  }) {
    return SpeechAmplifierConfig(
      gainLevel: (gainLevel ?? this.gainLevel).clamp(0.0, 1.0),
      noiseReduction: (noiseReduction ?? this.noiseReduction).clamp(0.0, 1.0),
      limiterEnabled: limiterEnabled ?? this.limiterEnabled,
    );
  }
}
