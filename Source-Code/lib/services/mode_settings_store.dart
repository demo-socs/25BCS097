import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/crowd_mode_profile.dart';
import '../models/listening_mode.dart';
import '../models/tv_audio_profile.dart';
import 'audio_capture_service.dart';

/// Persisted audio settings snapshot for Conversation, TV, or Crowd mode.
class ModeEngineSettings {
  const ModeEngineSettings({
    required this.modeKey,
    required this.presetName,
    required this.amplification,
    required this.noiseReduction,
    this.ambientAttenuation = 0.0,
    this.limiterEnabled = true,
    this.speechFocus = true,
    this.windGuard = false,
    this.bassDb = 0.0,
    this.midDb = 0.0,
    this.trebleDb = 0.0,
  });

  final String modeKey; // 'conversation', 'tv', 'crowd'
  final String presetName;
  final double amplification;
  final double noiseReduction;
  final double ambientAttenuation;
  final bool limiterEnabled;
  final bool speechFocus;
  final bool windGuard;
  final double bassDb;
  final double midDb;
  final double trebleDb;

  double get effectiveNoiseReduction {
    if (modeKey == 'crowd' && ambientAttenuation > 0) {
      return (noiseReduction * 0.7 + ambientAttenuation * 0.3).clamp(0.0, 1.0);
    }
    return noiseReduction.clamp(0.0, 1.0);
  }

  /// Pushes this mode's settings directly to the audio capture engine.
  Future<void> applyToEngine(AudioCaptureService service) {
    final displayMode = switch (modeKey) {
      'tv' => 'TV · $presetName',
      'crowd' => 'Crowd · $presetName',
      _ => presetName,
    };
    return service.updateProcessingParams(
      amplification: amplification,
      noiseReduction: effectiveNoiseReduction,
      limiterEnabled: limiterEnabled,
      speechFocus: speechFocus,
      mode: displayMode,
      bassDb: bassDb,
      midDb: midDb,
      trebleDb: trebleDb,
    );
  }

  Map<String, dynamic> toJson() => {
        'modeKey': modeKey,
        'presetName': presetName,
        'amplification': amplification,
        'noiseReduction': noiseReduction,
        'ambientAttenuation': ambientAttenuation,
        'limiterEnabled': limiterEnabled,
        'speechFocus': speechFocus,
        'windGuard': windGuard,
        'bassDb': bassDb,
        'midDb': midDb,
        'trebleDb': trebleDb,
      };

  static ModeEngineSettings fromJson(Map<String, dynamic> map, ModeEngineSettings fallback) {
    double asDouble(String key, double def, double min, double max) {
      final raw = map[key];
      final val = raw is num ? raw.toDouble() : def;
      return val.clamp(min, max);
    }

    return ModeEngineSettings(
      modeKey: map['modeKey']?.toString() ?? fallback.modeKey,
      presetName: map['presetName']?.toString() ?? fallback.presetName,
      amplification: asDouble('amplification', fallback.amplification, 0.0, 1.0),
      noiseReduction: asDouble('noiseReduction', fallback.noiseReduction, 0.0, 1.0),
      ambientAttenuation: asDouble('ambientAttenuation', fallback.ambientAttenuation, 0.0, 1.0),
      limiterEnabled: map['limiterEnabled'] is bool ? map['limiterEnabled'] as bool : fallback.limiterEnabled,
      speechFocus: map['speechFocus'] is bool ? map['speechFocus'] as bool : fallback.speechFocus,
      windGuard: map['windGuard'] is bool ? map['windGuard'] as bool : fallback.windGuard,
      bassDb: asDouble('bassDb', fallback.bassDb, -6.0, 6.0),
      midDb: asDouble('midDb', fallback.midDb, -6.0, 6.0),
      trebleDb: asDouble('trebleDb', fallback.trebleDb, -6.0, 6.0),
    );
  }

  factory ModeEngineSettings.conversationDefault() => ModeEngineSettings(
        modeKey: 'conversation',
        presetName: ListeningModes.conversation.name,
        amplification: ListeningModes.conversation.amplification,
        noiseReduction: ListeningModes.conversation.noiseReduction,
        limiterEnabled: ListeningModes.conversation.limiterEnabled,
        speechFocus: ListeningModes.conversation.speechFocus,
      );

  factory ModeEngineSettings.fromTvProfile(TvAudioProfile profile) => ModeEngineSettings(
        modeKey: 'tv',
        presetName: profile.presetName,
        amplification: profile.amplification,
        noiseReduction: profile.noiseReduction,
        limiterEnabled: profile.limiterEnabled,
        speechFocus: profile.speechFocus,
        bassDb: profile.bands.isNotEmpty ? profile.bands[0].gainDb : 0.0,
        midDb: profile.bands.length > 2 ? profile.bands[2].gainDb : 0.0,
        trebleDb: profile.bands.length > 3 ? profile.bands[3].gainDb : 0.0,
      );

  factory ModeEngineSettings.fromCrowdProfile(CrowdModeProfile profile) => ModeEngineSettings(
        modeKey: 'crowd',
        presetName: profile.presetName,
        amplification: profile.amplification,
        noiseReduction: profile.noiseReduction,
        ambientAttenuation: profile.ambientAttenuation,
        limiterEnabled: profile.limiterEnabled,
        speechFocus: profile.speechFocus,
        windGuard: profile.windGuard,
      );
}

/// Persists and restores each mode's saved settings (Conversation, TV, Crowd)
/// locally via SharedPreferences, with an in-memory fallback for tests.
class ModeSettingsStore {
  static const _prefix = 'hearmore_mode_settings_v1_';
  final Map<String, ModeEngineSettings> _memory = {};

  static ModeEngineSettings defaultFor(String modeKey) => switch (modeKey) {
        'tv' => ModeEngineSettings.fromTvProfile(TvAudioProfiles.dialogue),
        'crowd' => ModeEngineSettings.fromCrowdProfile(CrowdModeProfiles.cafe),
        _ => ModeEngineSettings.conversationDefault(),
      };

  Future<ModeEngineSettings> load(String modeKey) async {
    final fallback = defaultFor(modeKey);
    if (_memory.containsKey(modeKey)) {
      return _memory[modeKey]!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefix$modeKey');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final loaded = ModeEngineSettings.fromJson(decoded, fallback);
          _memory[modeKey] = loaded;
          return loaded;
        }
      }
    } catch (_) {
      // Fallback to default in restricted/test environments.
    }
    return fallback;
  }

  Future<void> save(ModeEngineSettings settings) async {
    _memory[settings.modeKey] = settings;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_prefix${settings.modeKey}', jsonEncode(settings.toJson()));
    } catch (_) {
      // Keep saved in memory if platform preferences are unavailable.
    }
  }

  Future<ModeEngineSettings> restoreAndApply(
    String modeKey,
    AudioCaptureService captureService,
  ) async {
    final settings = await load(modeKey);
    await settings.applyToEngine(captureService);
    return settings;
  }
}
