import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persisted audio, privacy, and app preferences for HearMore.
class AppSettingsData {
  const AppSettingsData({
    this.safeVolumeCeiling = true,
    this.feedbackPrevention = true,
    this.lowLatencyAudio = true,
    this.shareDiagnostics = false,
    this.largeText = false,
    this.highContrast = false,
    this.locationDataClearedAt,
    this.storedLocationCount = 0,
  });

  final bool safeVolumeCeiling;
  final bool feedbackPrevention;
  final bool lowLatencyAudio;
  final bool shareDiagnostics;
  final bool largeText;
  final bool highContrast;
  final DateTime? locationDataClearedAt;
  final int storedLocationCount;

  AppSettingsData copyWith({
    bool? safeVolumeCeiling,
    bool? feedbackPrevention,
    bool? lowLatencyAudio,
    bool? shareDiagnostics,
    bool? largeText,
    bool? highContrast,
    DateTime? locationDataClearedAt,
    bool clearLocationTimestamp = false,
    int? storedLocationCount,
  }) {
    return AppSettingsData(
      safeVolumeCeiling: safeVolumeCeiling ?? this.safeVolumeCeiling,
      feedbackPrevention: feedbackPrevention ?? this.feedbackPrevention,
      lowLatencyAudio: lowLatencyAudio ?? this.lowLatencyAudio,
      shareDiagnostics: shareDiagnostics ?? this.shareDiagnostics,
      largeText: largeText ?? this.largeText,
      highContrast: highContrast ?? this.highContrast,
      locationDataClearedAt:
          clearLocationTimestamp ? null : (locationDataClearedAt ?? this.locationDataClearedAt),
      storedLocationCount: storedLocationCount ?? this.storedLocationCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'safeVolumeCeiling': safeVolumeCeiling,
        'feedbackPrevention': feedbackPrevention,
        'lowLatencyAudio': lowLatencyAudio,
        'shareDiagnostics': shareDiagnostics,
        'largeText': largeText,
        'highContrast': highContrast,
        'locationDataClearedAt': locationDataClearedAt?.toIso8601String(),
        'storedLocationCount': storedLocationCount,
      };

  static AppSettingsData fromJson(Map<String, dynamic> map) {
    final clearedRaw = map['locationDataClearedAt'];
    return AppSettingsData(
      safeVolumeCeiling: map['safeVolumeCeiling'] != false,
      feedbackPrevention: map['feedbackPrevention'] != false,
      lowLatencyAudio: map['lowLatencyAudio'] != false,
      shareDiagnostics: map['shareDiagnostics'] == true,
      largeText: map['largeText'] == true,
      highContrast: map['highContrast'] == true,
      locationDataClearedAt:
          clearedRaw is String ? DateTime.tryParse(clearedRaw) : null,
      storedLocationCount:
          map['storedLocationCount'] is num ? (map['storedLocationCount'] as num).toInt() : 0,
    );
  }
}

/// Offline-first store for app preferences and clearing cached location data.
class AppSettingsStore {
  static const _settingsKey = 'hearmore_app_settings_v1';
  static const List<String> _locationDataKeys = [
    'hearmore_location_history_v1',
    'hearmore_last_location_v1',
    'hearmore_location_cache_v1',
  ];

  AppSettingsData? _memory;

  Future<AppSettingsData> load() async {
    if (_memory != null) return _memory!;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_settingsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _memory = AppSettingsData.fromJson(decoded);
          return _memory!;
        }
      }
    } catch (_) {
      // Fallback to defaults when SharedPreferences is unavailable.
    }
    _memory = const AppSettingsData();
    return _memory!;
  }

  Future<void> save(AppSettingsData settings) async {
    _memory = settings;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
    } catch (_) {
      // Keep in-memory state if platform preferences are unavailable.
    }
  }

  /// Removes any cached location keys from local storage and records the cleanup time.
  Future<AppSettingsData> clearLocationData() async {
    final current = await load();
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in _locationDataKeys) {
        await prefs.remove(key);
      }
    } catch (_) {
      // Safe no-op in tests or restricted environments.
    }
    final updated = current.copyWith(
      storedLocationCount: 0,
      locationDataClearedAt: DateTime.now(),
    );
    await save(updated);
    return updated;
  }

  Future<AppSettingsData> resetToDefaults() async {
    const defaults = AppSettingsData();
    await save(defaults);
    return defaults;
  }
}
