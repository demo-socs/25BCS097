/// Single frequency band in the TV Mode equalizer.
class TvEqBand {
  const TvEqBand({
    required this.frequencyLabel,
    required this.roleLabel,
    required this.gainDb,
  });

  final String frequencyLabel;
  final String roleLabel;
  final double gainDb;

  TvEqBand copyWith({double? gainDb}) {
    return TvEqBand(
      frequencyLabel: frequencyLabel,
      roleLabel: roleLabel,
      gainDb: (gainDb ?? this.gainDb).clamp(-6.0, 6.0),
    );
  }
}

/// Clear description of an audio input/output source for TV listening.
class TvInputSource {
  const TvInputSource({
    required this.title,
    required this.statusLabel,
    required this.description,
    required this.supported,
  });

  final String title;
  final String statusLabel;
  final String description;
  final bool supported;
}

/// Dedicated audio profile and 5-band equalizer for TV Mode.
class TvAudioProfile {
  const TvAudioProfile({
    required this.presetName,
    required this.description,
    required this.amplification,
    required this.noiseReduction,
    required this.limiterEnabled,
    required this.speechFocus,
    required this.bands,
  });

  final String presetName;
  final String description;
  final double amplification;
  final double noiseReduction;
  final bool limiterEnabled;
  final bool speechFocus;
  final List<TvEqBand> bands;

  TvAudioProfile copyWith({
    String? presetName,
    String? description,
    double? amplification,
    double? noiseReduction,
    bool? limiterEnabled,
    bool? speechFocus,
    List<TvEqBand>? bands,
  }) {
    return TvAudioProfile(
      presetName: presetName ?? this.presetName,
      description: description ?? this.description,
      amplification: (amplification ?? this.amplification).clamp(0.0, 1.0),
      noiseReduction: (noiseReduction ?? this.noiseReduction).clamp(0.0, 1.0),
      limiterEnabled: limiterEnabled ?? this.limiterEnabled,
      speechFocus: speechFocus ?? this.speechFocus,
      bands: bands ?? this.bands,
    );
  }

  TvAudioProfile withBandGain(int index, double gainDb) {
    final updated = List<TvEqBand>.from(bands);
    updated[index] = updated[index].copyWith(gainDb: gainDb);
    return copyWith(bands: updated);
  }
}

abstract final class TvAudioProfiles {
  static const TvAudioProfile dialogue = TvAudioProfile(
    presetName: 'Dialogue',
    description: 'Lifts mid-high vocal frequencies and trims low rumble for clear TV speech.',
    amplification: 0.38,
    noiseReduction: 0.45,
    limiterEnabled: true,
    speechFocus: true,
    bands: [
      TvEqBand(frequencyLabel: '120 Hz', roleLabel: 'Rumble', gainDb: -2.0),
      TvEqBand(frequencyLabel: '400 Hz', roleLabel: 'Warmth', gainDb: 0.0),
      TvEqBand(frequencyLabel: '1 kHz', roleLabel: 'Dialogue', gainDb: 3.0),
      TvEqBand(frequencyLabel: '3 kHz', roleLabel: 'Clarity', gainDb: 4.0),
      TvEqBand(frequencyLabel: '8 kHz', roleLabel: 'Presence', gainDb: 1.5),
    ],
  );

  static const TvAudioProfile balanced = TvAudioProfile(
    presetName: 'Balanced',
    description: 'Even frequency response suited for news, documentaries, and everyday viewing.',
    amplification: 0.35,
    noiseReduction: 0.40,
    limiterEnabled: true,
    speechFocus: true,
    bands: [
      TvEqBand(frequencyLabel: '120 Hz', roleLabel: 'Rumble', gainDb: 0.0),
      TvEqBand(frequencyLabel: '400 Hz', roleLabel: 'Warmth', gainDb: 0.0),
      TvEqBand(frequencyLabel: '1 kHz', roleLabel: 'Dialogue', gainDb: 1.0),
      TvEqBand(frequencyLabel: '3 kHz', roleLabel: 'Clarity', gainDb: 1.5),
      TvEqBand(frequencyLabel: '8 kHz', roleLabel: 'Presence', gainDb: 0.5),
    ],
  );

  static const TvAudioProfile night = TvAudioProfile(
    presetName: 'Night',
    description: 'Softens loud bass effects and keeps quiet late-night speech intelligible.',
    amplification: 0.32,
    noiseReduction: 0.55,
    limiterEnabled: true,
    speechFocus: true,
    bands: [
      TvEqBand(frequencyLabel: '120 Hz', roleLabel: 'Rumble', gainDb: -4.5),
      TvEqBand(frequencyLabel: '400 Hz', roleLabel: 'Warmth', gainDb: -1.5),
      TvEqBand(frequencyLabel: '1 kHz', roleLabel: 'Dialogue', gainDb: 2.5),
      TvEqBand(frequencyLabel: '3 kHz', roleLabel: 'Clarity', gainDb: 3.5),
      TvEqBand(frequencyLabel: '8 kHz', roleLabel: 'Presence', gainDb: -0.5),
    ],
  );

  static const TvAudioProfile cinema = TvAudioProfile(
    presetName: 'Cinema',
    description: 'Adds subtle depth and brightness while keeping spoken lines protected.',
    amplification: 0.40,
    noiseReduction: 0.38,
    limiterEnabled: true,
    speechFocus: false,
    bands: [
      TvEqBand(frequencyLabel: '120 Hz', roleLabel: 'Rumble', gainDb: 2.0),
      TvEqBand(frequencyLabel: '400 Hz', roleLabel: 'Warmth', gainDb: 1.0),
      TvEqBand(frequencyLabel: '1 kHz', roleLabel: 'Dialogue', gainDb: 0.5),
      TvEqBand(frequencyLabel: '3 kHz', roleLabel: 'Clarity', gainDb: 2.0),
      TvEqBand(frequencyLabel: '8 kHz', roleLabel: 'Presence', gainDb: 2.5),
    ],
  );

  static const List<TvAudioProfile> all = [
    dialogue,
    balanced,
    night,
    cinema,
  ];

  static const List<TvInputSource> supportedInputSources = [
    TvInputSource(
      title: 'Device microphone (TV speakers)',
      statusLabel: 'Supported',
      description:
          'Place your phone in front of the TV speakers to capture room audio and enhance dialogue in real time.',
      supported: true,
    ),
    TvInputSource(
      title: 'Wired earphones & headset mic',
      statusLabel: 'Supported',
      description:
          'Delivers processed TV audio with very low latency and prevents speaker-to-microphone feedback.',
      supported: true,
    ),
    TvInputSource(
      title: 'Bluetooth earphones (output)',
      statusLabel: 'Supported',
      description:
          'Listen wirelessly via supported A2DP, SCO, or LE Bluetooth earphones. Wireless delay may vary by device.',
      supported: true,
    ),
    TvInputSource(
      title: 'USB / 3.5mm line-in adapter',
      statusLabel: 'Optional',
      description:
          'Works only with Android devices and external adapters that expose a compatible audio input source.',
      supported: false,
    ),
    TvInputSource(
      title: 'Direct HDMI ARC / Optical cable',
      statusLabel: 'Not direct',
      description:
          'Phones cannot receive raw HDMI ARC or optical signals directly. Use a TV Bluetooth transmitter instead.',
      supported: false,
    ),
  ];
}
