/// Audio profile tailored for noisy, crowded environments.
class CrowdModeProfile {
  const CrowdModeProfile({
    required this.presetName,
    required this.description,
    required this.amplification,
    required this.noiseReduction,
    required this.ambientAttenuation,
    this.limiterEnabled = true,
    this.speechFocus = true,
    this.windGuard = false,
  });

  final String presetName;
  final String description;
  final double amplification;
  final double noiseReduction;
  final double ambientAttenuation;
  final bool limiterEnabled;
  final bool speechFocus;
  final bool windGuard;

  CrowdModeProfile copyWith({
    String? presetName,
    String? description,
    double? amplification,
    double? noiseReduction,
    double? ambientAttenuation,
    bool? limiterEnabled,
    bool? speechFocus,
    bool? windGuard,
  }) {
    return CrowdModeProfile(
      presetName: presetName ?? this.presetName,
      description: description ?? this.description,
      amplification: (amplification ?? this.amplification).clamp(0.0, 1.0),
      noiseReduction: (noiseReduction ?? this.noiseReduction).clamp(0.0, 1.0),
      ambientAttenuation: (ambientAttenuation ?? this.ambientAttenuation).clamp(0.0, 1.0),
      limiterEnabled: limiterEnabled ?? this.limiterEnabled,
      speechFocus: speechFocus ?? this.speechFocus,
      windGuard: windGuard ?? this.windGuard,
    );
  }
}

abstract final class CrowdModeProfiles {
  static const CrowdModeProfile cafe = CrowdModeProfile(
    presetName: 'Café',
    description: 'Suppresses steady coffee-shop chatter while keeping nearby voices sharp.',
    amplification: 0.42,
    noiseReduction: 0.84,
    ambientAttenuation: 0.68,
    limiterEnabled: true,
    speechFocus: true,
    windGuard: false,
  );

  static const CrowdModeProfile restaurant = CrowdModeProfile(
    presetName: 'Restaurant',
    description: 'Reduces clatter and overlapping table noise for face-to-face conversations.',
    amplification: 0.40,
    noiseReduction: 0.80,
    ambientAttenuation: 0.62,
    limiterEnabled: true,
    speechFocus: true,
    windGuard: false,
  );

  static const CrowdModeProfile street = CrowdModeProfile(
    presetName: 'Street',
    description: 'Cuts traffic rumble and outdoor wind gusts while prioritizing nearby speech.',
    amplification: 0.46,
    noiseReduction: 0.88,
    ambientAttenuation: 0.75,
    limiterEnabled: true,
    speechFocus: true,
    windGuard: true,
  );

  static const CrowdModeProfile transit = CrowdModeProfile(
    presetName: 'Transit',
    description: 'Strong steady-engine and crowd filtering for stations, buses, and trains.',
    amplification: 0.44,
    noiseReduction: 0.90,
    ambientAttenuation: 0.82,
    limiterEnabled: true,
    speechFocus: true,
    windGuard: true,
  );

  static const List<CrowdModeProfile> all = [
    cafe,
    restaurant,
    street,
    transit,
  ];
}
