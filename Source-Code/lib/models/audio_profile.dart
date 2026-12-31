import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Saved user audio profile storing preferred amplification, noise filtering,
/// limiter, speech focus, and 3-band tone settings.
class AudioProfile {
  const AudioProfile({
    required this.id,
    required this.name,
    this.mode = 'Conversation',
    this.amplification = 0.40,
    this.noiseReduction = 0.65,
    this.limiterEnabled = true,
    this.speechFocus = true,
    this.bassDb = 0.0,
    this.midDb = 0.0,
    this.trebleDb = 0.0,
  });

  final String id;
  final String name;
  final String mode;
  final double amplification;
  final double noiseReduction;
  final bool limiterEnabled;
  final bool speechFocus;
  final double bassDb;
  final double midDb;
  final double trebleDb;

  AudioProfile copyWith({
    String? id,
    String? name,
    String? mode,
    double? amplification,
    double? noiseReduction,
    bool? limiterEnabled,
    bool? speechFocus,
    double? bassDb,
    double? midDb,
    double? trebleDb,
  }) {
    return AudioProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      mode: mode ?? this.mode,
      amplification: (amplification ?? this.amplification).clamp(0.0, 1.0),
      noiseReduction: (noiseReduction ?? this.noiseReduction).clamp(0.0, 1.0),
      limiterEnabled: limiterEnabled ?? this.limiterEnabled,
      speechFocus: speechFocus ?? this.speechFocus,
      bassDb: (bassDb ?? this.bassDb).clamp(-6.0, 6.0),
      midDb: (midDb ?? this.midDb).clamp(-6.0, 6.0),
      trebleDb: (trebleDb ?? this.trebleDb).clamp(-6.0, 6.0),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mode': mode,
        'amplification': amplification,
        'noiseReduction': noiseReduction,
        'limiterEnabled': limiterEnabled,
        'speechFocus': speechFocus,
        'bassDb': bassDb,
        'midDb': midDb,
        'trebleDb': trebleDb,
      };

  static AudioProfile fromJson(Map<String, dynamic> map) {
    double asDouble(String key, double fallback, double min, double max) {
      final raw = map[key];
      final value = raw is num ? raw.toDouble() : fallback;
      return value.clamp(min, max);
    }

    return AudioProfile(
      id: map['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: map['name']?.toString().trim().isNotEmpty == true
          ? map['name'].toString().trim()
          : 'My Profile',
      mode: map['mode']?.toString() ?? 'Conversation',
      amplification: asDouble('amplification', 0.40, 0.0, 1.0),
      noiseReduction: asDouble('noiseReduction', 0.65, 0.0, 1.0),
      limiterEnabled: map['limiterEnabled'] != false,
      speechFocus: map['speechFocus'] != false,
      bassDb: asDouble('bassDb', 0.0, -6.0, 6.0),
      midDb: asDouble('midDb', 0.0, -6.0, 6.0),
      trebleDb: asDouble('trebleDb', 0.0, -6.0, 6.0),
    );
  }
}

/// Offline-first store for creating, editing, selecting, saving, and deleting
/// user audio profiles, with an in-memory fallback for tests.
class AudioProfileStore {
  static const _profilesKey = 'hearmore_audio_profiles_v1';
  static const _activeIdKey = 'hearmore_active_profile_id_v1';

  static const List<AudioProfile> defaultProfiles = [
    AudioProfile(
      id: 'default-conversation',
      name: 'Daily Conversation',
      mode: 'Conversation',
      amplification: 0.45,
      noiseReduction: 0.72,
      limiterEnabled: true,
      speechFocus: true,
      bassDb: -1.5,
      midDb: 3.0,
      trebleDb: 2.0,
    ),
    AudioProfile(
      id: 'default-tv',
      name: 'TV Dialogue',
      mode: 'TV',
      amplification: 0.38,
      noiseReduction: 0.45,
      limiterEnabled: true,
      speechFocus: true,
      bassDb: -2.0,
      midDb: 3.0,
      trebleDb: 4.0,
    ),
  ];

  List<AudioProfile>? _memoryProfiles;
  String? _memoryActiveId;
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_profilesKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _memoryProfiles = decoded
              .whereType<Map>()
              .map((m) => AudioProfile.fromJson(Map<String, dynamic>.from(m)))
              .toList();
        }
      }
      _memoryActiveId = prefs.getString(_activeIdKey);
    } catch (_) {
      // Use in-memory store when platform preferences are unavailable.
    }

    if (_memoryProfiles == null || _memoryProfiles!.isEmpty) {
      _memoryProfiles = List<AudioProfile>.from(defaultProfiles);
    }
    if (_memoryActiveId == null ||
        !_memoryProfiles!.any((p) => p.id == _memoryActiveId)) {
      _memoryActiveId = _memoryProfiles!.first.id;
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _profilesKey,
        jsonEncode((_memoryProfiles ?? []).map((p) => p.toJson()).toList()),
      );
      if (_memoryActiveId != null) {
        await prefs.setString(_activeIdKey, _memoryActiveId!);
      } else {
        await prefs.remove(_activeIdKey);
      }
    } catch (_) {
      // Keep in-memory state if persistence fails.
    }
  }

  Future<List<AudioProfile>> loadProfiles() async {
    await _ensureLoaded();
    return List<AudioProfile>.unmodifiable(_memoryProfiles!);
  }

  Future<String?> loadActiveProfileId() async {
    await _ensureLoaded();
    return _memoryActiveId;
  }

  Future<void> saveProfile(AudioProfile profile) async {
    await _ensureLoaded();
    final list = _memoryProfiles!;
    final index = list.indexWhere((p) => p.id == profile.id);
    if (index >= 0) {
      list[index] = profile;
    } else {
      list.add(profile);
    }
    _memoryActiveId ??= profile.id;
    await _persist();
  }

  Future<void> setActiveProfile(String id) async {
    await _ensureLoaded();
    if (_memoryProfiles!.any((p) => p.id == id)) {
      _memoryActiveId = id;
      await _persist();
    }
  }

  Future<void> deleteProfile(String id) async {
    await _ensureLoaded();
    final list = _memoryProfiles!;
    if (list.length <= 1) return; // Always keep at least one fallback profile.
    list.removeWhere((p) => p.id == id);
    if (_memoryActiveId == id && list.isNotEmpty) {
      _memoryActiveId = list.first.id;
    }
    await _persist();
  }
}
