/// Preset configuration connecting a listening mode directly to the audio engine.
class ListeningModePreset {
  const ListeningModePreset({
    required this.id,
    required this.name,
    required this.description,
    required this.amplification,
    required this.noiseReduction,
    this.limiterEnabled = true,
    this.speechFocus = false,
  });

  final String id;
  final String name;
  final String description;
  final double amplification;
  final double noiseReduction;
  final bool limiterEnabled;
  final bool speechFocus;
}

/// Built-in HearMore listening mode presets.
abstract final class ListeningModes {
  static const ListeningModePreset conversation = ListeningModePreset(
    id: 'conversation',
    name: 'Conversation',
    description: 'Speech-focused boost with strong background noise suppression for face-to-face talks.',
    amplification: 0.45,
    noiseReduction: 0.72,
    limiterEnabled: true,
    speechFocus: true,
  );

  static const ListeningModePreset outdoor = ListeningModePreset(
    id: 'outdoor',
    name: 'Outdoor',
    description: 'Higher wind and traffic suppression while keeping nearby voices clear.',
    amplification: 0.50,
    noiseReduction: 0.80,
    limiterEnabled: true,
    speechFocus: true,
  );

  static const ListeningModePreset quiet = ListeningModePreset(
    id: 'quiet',
    name: 'Quiet',
    description: 'Gentle amplification with light noise filtering for calm indoor rooms.',
    amplification: 0.30,
    noiseReduction: 0.35,
    limiterEnabled: true,
    speechFocus: false,
  );

  static const ListeningModePreset focus = ListeningModePreset(
    id: 'focus',
    name: 'Focus',
    description: 'Maximum steady-noise reduction to help you concentrate on primary speech.',
    amplification: 0.40,
    noiseReduction: 0.85,
    limiterEnabled: true,
    speechFocus: true,
  );

  static const ListeningModePreset tv = ListeningModePreset(
    id: 'tv',
    name: 'TV',
    description: 'Dialogue-tuned EQ and comfortable peak limiting for television viewing.',
    amplification: 0.38,
    noiseReduction: 0.45,
    limiterEnabled: true,
    speechFocus: true,
  );

  static const ListeningModePreset crowd = ListeningModePreset(
    id: 'crowd',
    name: 'Crowd',
    description: 'Strong chatter suppression and speech focus for busy public environments.',
    amplification: 0.42,
    noiseReduction: 0.84,
    limiterEnabled: true,
    speechFocus: true,
  );

  static const List<ListeningModePreset> all = [
    conversation,
    outdoor,
    quiet,
    focus,
    tv,
    crowd,
  ];

  static ListeningModePreset byName(String name) {
    final normalized = name.trim().toLowerCase();
    for (final preset in all) {
      if (preset.name.toLowerCase() == normalized || preset.id == normalized) {
        return preset;
      }
    }
    return conversation;
  }
}
