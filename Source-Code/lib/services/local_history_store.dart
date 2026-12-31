import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Metadata for a listening session.
///
/// Privacy guarantee: stores only numeric session metadata (mode, duration,
/// gain/noise settings, timestamp). Conversations and audio are NEVER saved.
class ListeningSessionRecord {
  const ListeningSessionRecord({
    required this.id,
    required this.mode,
    required this.durationSeconds,
    required this.amplification,
    required this.noiseReduction,
    required this.timestamp,
  });

  final String id;
  final String mode;
  final int durationSeconds;
  final double amplification;
  final double noiseReduction;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => {
        'id': id,
        'mode': mode,
        'durationSeconds': durationSeconds,
        'amplification': amplification,
        'noiseReduction': noiseReduction,
        'timestamp': timestamp.toIso8601String(),
      };

  static ListeningSessionRecord fromJson(Map<String, dynamic> map) {
    return ListeningSessionRecord(
      id: map['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
      mode: map['mode']?.toString() ?? 'Conversation',
      durationSeconds:
          map['durationSeconds'] is num ? (map['durationSeconds'] as num).toInt() : 0,
      amplification:
          map['amplification'] is num ? (map['amplification'] as num).toDouble().clamp(0.0, 1.0) : 0.35,
      noiseReduction:
          map['noiseReduction'] is num ? (map['noiseReduction'] as num).toDouble().clamp(0.0, 1.0) : 0.55,
      timestamp: DateTime.tryParse(map['timestamp']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

/// Summary metadata for a completed preliminary hearing screening.
class ScreeningHistoryRecord {
  const ScreeningHistoryRecord({
    required this.id,
    required this.heardCount,
    required this.totalPrompts,
    required this.leftEarHeard,
    required this.rightEarHeard,
    required this.averageResponseTimeMs,
    required this.timestamp,
  });

  final String id;
  final int heardCount;
  final int totalPrompts;
  final int leftEarHeard;
  final int rightEarHeard;
  final int averageResponseTimeMs;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => {
        'id': id,
        'heardCount': heardCount,
        'totalPrompts': totalPrompts,
        'leftEarHeard': leftEarHeard,
        'rightEarHeard': rightEarHeard,
        'averageResponseTimeMs': averageResponseTimeMs,
        'timestamp': timestamp.toIso8601String(),
      };

  static ScreeningHistoryRecord fromJson(Map<String, dynamic> map) {
    int asInt(String key) => map[key] is num ? (map[key] as num).toInt() : 0;
    return ScreeningHistoryRecord(
      id: map['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
      heardCount: asInt('heardCount'),
      totalPrompts: asInt('totalPrompts'),
      leftEarHeard: asInt('leftEarHeard'),
      rightEarHeard: asInt('rightEarHeard'),
      averageResponseTimeMs: asInt('averageResponseTimeMs'),
      timestamp: DateTime.tryParse(map['timestamp']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

/// Offline-first store for listening session metadata and screening summaries.
/// Never stores audio recordings or conversation content.
class LocalHistoryStore {
  static const _sessionsKey = 'hearmore_listening_history_v1';
  static const _screeningsKey = 'hearmore_screening_history_v1';

  final List<ListeningSessionRecord> _memorySessions = [];
  final List<ScreeningHistoryRecord> _memoryScreenings = [];
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawSessions = prefs.getString(_sessionsKey);
      if (rawSessions != null && rawSessions.isNotEmpty) {
        final decoded = jsonDecode(rawSessions);
        if (decoded is List) {
          _memorySessions
            ..clear()
            ..addAll(
              decoded
                  .whereType<Map>()
                  .map((m) => ListeningSessionRecord.fromJson(Map<String, dynamic>.from(m))),
            );
        }
      }
      final rawScreenings = prefs.getString(_screeningsKey);
      if (rawScreenings != null && rawScreenings.isNotEmpty) {
        final decoded = jsonDecode(rawScreenings);
        if (decoded is List) {
          _memoryScreenings
            ..clear()
            ..addAll(
              decoded
                  .whereType<Map>()
                  .map((m) => ScreeningHistoryRecord.fromJson(Map<String, dynamic>.from(m))),
            );
        }
      }
    } catch (_) {
      // Fall back to in-memory lists when platform preferences are unavailable.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _sessionsKey,
        jsonEncode(_memorySessions.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _screeningsKey,
        jsonEncode(_memoryScreenings.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      // Keep in-memory state if persistence fails.
    }
  }

  Future<List<ListeningSessionRecord>> loadSessions() async {
    await _ensureLoaded();
    return List<ListeningSessionRecord>.unmodifiable(_memorySessions);
  }

  Future<List<ScreeningHistoryRecord>> loadScreenings() async {
    await _ensureLoaded();
    return List<ScreeningHistoryRecord>.unmodifiable(_memoryScreenings);
  }

  Future<void> addSession(ListeningSessionRecord record) async {
    await _ensureLoaded();
    _memorySessions.insert(0, record);
    await _persist();
  }

  Future<void> addScreening(ScreeningHistoryRecord record) async {
    await _ensureLoaded();
    _memoryScreenings.insert(0, record);
    await _persist();
  }

  Future<void> deleteSession(String id) async {
    await _ensureLoaded();
    _memorySessions.removeWhere((e) => e.id == id);
    await _persist();
  }

  Future<void> deleteScreening(String id) async {
    await _ensureLoaded();
    _memoryScreenings.removeWhere((e) => e.id == id);
    await _persist();
  }

  Future<void> clearAll() async {
    await _ensureLoaded();
    _memorySessions.clear();
    _memoryScreenings.clear();
    await _persist();
  }
}
