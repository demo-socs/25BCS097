import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 3-band tone control settings (Bass, Midrange, Treble) in decibels.
class ToneSettings {
  const ToneSettings({
    required this.presetName,
    required this.bassDb,
    required this.midDb,
    required this.trebleDb,
  });

  static const double minDb = -6.0;
  static const double maxDb = 6.0;

  final String presetName;
  final double bassDb;
  final double midDb;
  final double trebleDb;

  ToneSettings copyWith({
    String? presetName,
    double? bassDb,
    double? midDb,
    double? trebleDb,
  }) {
    return ToneSettings(
      presetName: presetName ?? this.presetName,
      bassDb: (bassDb ?? this.bassDb).clamp(minDb, maxDb),
      midDb: (midDb ?? this.midDb).clamp(minDb, maxDb),
      trebleDb: (trebleDb ?? this.trebleDb).clamp(minDb, maxDb),
    );
  }

  Map<String, dynamic> toJson() => {
        'presetName': presetName,
        'bassDb': bassDb,
        'midDb': midDb,
        'trebleDb': trebleDb,
      };

  static ToneSettings fromJson(Map<String, dynamic> map) {
    final name = map['presetName'];
    final bass = map['bassDb'];
    final mid = map['midDb'];
    final treble = map['trebleDb'];
    return ToneSettings(
      presetName: name is String && name.isNotEmpty ? name : 'Custom',
      bassDb: (bass is num ? bass.toDouble() : 0.0).clamp(minDb, maxDb),
      midDb: (mid is num ? mid.toDouble() : 0.0).clamp(minDb, maxDb),
      trebleDb: (treble is num ? treble.toDouble() : 0.0).clamp(minDb, maxDb),
    );
  }
}

/// Built-in tone equalizer presets.
abstract final class TonePresets {
  static const ToneSettings balanced = ToneSettings(
    presetName: 'Balanced',
    bassDb: 0.0,
    midDb: 0.0,
    trebleDb: 0.0,
  );

  static const ToneSettings voiceBoost = ToneSettings(
    presetName: 'Voice Boost',
    bassDb: -2.0,
    midDb: 4.0,
    trebleDb: 2.5,
  );

  static const ToneSettings warm = ToneSettings(
    presetName: 'Warm',
    bassDb: 3.0,
    midDb: 1.0,
    trebleDb: -1.5,
  );

  static const ToneSettings bright = ToneSettings(
    presetName: 'Bright',
    bassDb: -1.0,
    midDb: 1.5,
    trebleDb: 4.0,
  );

  static const List<ToneSettings> all = [
    balanced,
    voiceBoost,
    warm,
    bright,
  ];
}

/// Persists tone settings locally with an in-memory fallback for tests.
class ToneSettingsStore {
  static const _storageKey = 'hearmore_tone_settings_v1';
  ToneSettings? _memory;

  Future<ToneSettings> load() async {
    if (_memory != null) return _memory!;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final loaded = ToneSettings.fromJson(decoded);
          _memory = loaded;
          return loaded;
        }
      }
    } catch (_) {
      // Fallback to default tone preset if SharedPreferences is unavailable.
    }
    return TonePresets.balanced;
  }

  Future<void> save(ToneSettings settings) async {
    _memory = settings;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(settings.toJson()));
    } catch (_) {
      // Keep saved in memory when platform preferences are unavailable.
    }
  }
}
