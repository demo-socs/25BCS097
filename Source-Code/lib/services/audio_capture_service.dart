import 'dart:async';

import 'package:flutter/services.dart';

/// Lifecycle state reported by the low-latency microphone capture engine.
enum AudioCaptureState {
  idle,
  starting,
  running,
  paused,
  error,
}

/// Active audio output route reported by the Android audio system.
class AudioOutputRoute {
  const AudioOutputRoute({
    required this.connected,
    required this.routeType,
    required this.label,
  });

  const AudioOutputRoute.unknown()
      : connected = false,
        routeType = 'speaker',
        label = 'No earphones connected';

  final bool connected;
  final String routeType;
  final String label;

  static AudioOutputRoute fromMap(Map<dynamic, dynamic> map) {
    return AudioOutputRoute(
      connected: map['connected'] == true,
      routeType: map['routeType']?.toString() ?? 'speaker',
      label: map['label']?.toString() ?? 'No earphones connected',
    );
  }
}

/// Event emitted from the native Android audio capture stream.
class AudioCaptureEvent {
  const AudioCaptureEvent._({
    this.state,
    this.level,
    this.limiterActive,
    this.noiseSuppressionActive,
    this.focusStatus,
    this.route,
    this.errorCode,
    this.errorMessage,
  });

  const AudioCaptureEvent.state(AudioCaptureState state) : this._(state: state);
  const AudioCaptureEvent.level(
    double level, {
    bool limiterActive = false,
    bool noiseSuppressionActive = false,
  }) : this._(
          level: level,
          limiterActive: limiterActive,
          noiseSuppressionActive: noiseSuppressionActive,
        );
  const AudioCaptureEvent.focus(String status) : this._(focusStatus: status);
  const AudioCaptureEvent.route(AudioOutputRoute route) : this._(route: route);
  const AudioCaptureEvent.error(String code, String message)
      : this._(state: AudioCaptureState.error, errorCode: code, errorMessage: message);

  final AudioCaptureState? state;
  final double? level;
  final bool? limiterActive;
  final bool? noiseSuppressionActive;
  final String? focusStatus;
  final AudioOutputRoute? route;
  final String? errorCode;
  final String? errorMessage;

  static AudioCaptureEvent? fromPlatformMap(Object? raw) {
    if (raw is! Map) return null;
    final type = raw['type'];
    switch (type) {
      case 'state':
        final state = switch (raw['state']) {
          'running' => AudioCaptureState.running,
          'paused' => AudioCaptureState.paused,
          'error' => AudioCaptureState.error,
          _ => AudioCaptureState.idle,
        };
        return AudioCaptureEvent.state(state);
      case 'level':
        final value = raw['level'];
        if (value is num) {
          return AudioCaptureEvent.level(
            value.toDouble().clamp(0.0, 1.0),
            limiterActive: raw['limiterActive'] == true,
            noiseSuppressionActive: raw['noiseSuppressionActive'] == true,
          );
        }
        return null;
      case 'focus':
        final status = raw['status'];
        if (status is String) {
          return AudioCaptureEvent.focus(status);
        }
        return null;
      case 'route':
        return AudioCaptureEvent.route(AudioOutputRoute.fromMap(raw));
      case 'error':
        final code = raw['code']?.toString() ?? 'CAPTURE_ERROR';
        final message = raw['message']?.toString() ?? 'Microphone capture error.';
        return AudioCaptureEvent.error(code, message);
      default:
        return null;
    }
  }
}

/// Result of attempting to start microphone capture.
class AudioCaptureStartResult {
  const AudioCaptureStartResult.ok({this.sampleRate})
      : success = true,
        errorMessage = null;

  const AudioCaptureStartResult.fail(this.errorMessage)
      : success = false,
        sampleRate = null;

  final bool success;
  final int? sampleRate;
  final String? errorMessage;
}

/// Abstraction over low-latency foreground microphone capture and playback.
abstract class AudioCaptureService {
  const AudioCaptureService();

  Stream<AudioCaptureEvent> get events;
  Future<AudioCaptureStartResult> start();
  Future<void> stop();
  Future<AudioOutputRoute> getOutputRoute();
  Future<void> updateProcessingParams({
    required double amplification,
    required double noiseReduction,
    bool limiterEnabled = true,
    bool speechFocus = true,
    String mode = 'Conversation',
    double bassDb = 0.0,
    double midDb = 0.0,
    double trebleDb = 0.0,
  });
}

class PlatformAudioCaptureService extends AudioCaptureService {
  const PlatformAudioCaptureService();

  static const MethodChannel _channel =
      MethodChannel('com.example.rainwater_calculator/audio_capture');
  static const EventChannel _eventChannel =
      EventChannel('com.example.rainwater_calculator/audio_capture_events');

  @override
  Stream<AudioCaptureEvent> get events {
    try {
      return _eventChannel
          .receiveBroadcastStream()
          .map(AudioCaptureEvent.fromPlatformMap)
          .where((event) => event != null)
          .cast<AudioCaptureEvent>();
    } on MissingPluginException {
      return const Stream<AudioCaptureEvent>.empty();
    }
  }

  @override
  Future<AudioCaptureStartResult> start() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('start');
      final sampleRate = (result?['sampleRate'] as num?)?.toInt();
      return AudioCaptureStartResult.ok(sampleRate: sampleRate);
    } on PlatformException catch (e) {
      return AudioCaptureStartResult.fail(
        e.message ?? 'Could not start low-latency microphone capture.',
      );
    } on MissingPluginException {
      return const AudioCaptureStartResult.fail(
        'Native Android audio capture is not available on this platform.',
      );
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      // Safe no-op during teardown.
    } on MissingPluginException {
      // Safe no-op when native channel is absent.
    }
  }

  @override
  Future<AudioOutputRoute> getOutputRoute() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getOutputRoute');
      if (result != null) return AudioOutputRoute.fromMap(result);
    } on PlatformException {
      // Fall through to safe default.
    } on MissingPluginException {
      // Fall through to safe default.
    }
    return const AudioOutputRoute.unknown();
  }

  @override
  Future<void> updateProcessingParams({
    required double amplification,
    required double noiseReduction,
    bool limiterEnabled = true,
    bool speechFocus = true,
    String mode = 'Conversation',
    double bassDb = 0.0,
    double midDb = 0.0,
    double trebleDb = 0.0,
  }) async {
    try {
      await _channel.invokeMethod<void>('setProcessingParams', {
        'amplification': amplification,
        'noiseReduction': noiseReduction,
        'limiterEnabled': limiterEnabled,
        'speechFocus': speechFocus,
        'mode': mode,
        'bassDb': bassDb,
        'midDb': midDb,
        'trebleDb': trebleDb,
      });
    } on PlatformException {
      // Safe no-op.
    } on MissingPluginException {
      // Safe no-op.
    }
  }
}
