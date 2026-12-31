import 'package:flutter/services.dart';

/// Represents the current state of microphone permission.
enum MicrophonePermissionStatus {
  granted,
  denied,
  permanentlyDenied,
}

/// Abstraction for checking and requesting runtime microphone access.
///
/// The default implementation delegates to a native platform channel
/// (`com.example.rainwater_calculator/permissions`). If the native handler is
/// not yet registered, it safely fails closed (`denied`) rather than starting
/// audio capture without explicit permission.
abstract class MicrophonePermissionService {
  const MicrophonePermissionService();

  Future<MicrophonePermissionStatus> checkPermission();
  Future<MicrophonePermissionStatus> requestPermission();
  Future<void> openAppSettings();
}

class PlatformMicrophonePermissionService extends MicrophonePermissionService {
  const PlatformMicrophonePermissionService();

  static const MethodChannel _channel =
      MethodChannel('com.example.rainwater_calculator/permissions');

  MicrophonePermissionStatus _parseStatus(Object? raw) {
    return switch (raw) {
      'granted' => MicrophonePermissionStatus.granted,
      'permanentlyDenied' => MicrophonePermissionStatus.permanentlyDenied,
      _ => MicrophonePermissionStatus.denied,
    };
  }

  @override
  Future<MicrophonePermissionStatus> checkPermission() async {
    try {
      final result = await _channel.invokeMethod<String>('checkMicrophonePermission');
      return _parseStatus(result);
    } on PlatformException {
      return MicrophonePermissionStatus.denied;
    } on MissingPluginException {
      return MicrophonePermissionStatus.denied;
    }
  }

  @override
  Future<MicrophonePermissionStatus> requestPermission() async {
    try {
      final result = await _channel.invokeMethod<String>('requestMicrophonePermission');
      return _parseStatus(result);
    } on PlatformException {
      return MicrophonePermissionStatus.denied;
    } on MissingPluginException {
      return MicrophonePermissionStatus.denied;
    }
  }

  @override
  Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<void>('openAppSettings');
    } on PlatformException {
      // No-op if unavailable on this platform.
    } on MissingPluginException {
      // No-op if native handler is not attached.
    }
  }
}
