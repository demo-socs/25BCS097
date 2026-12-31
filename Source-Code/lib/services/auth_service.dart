import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Represents a signed-in user session (never holds passwords or hashes).
class AuthUser {
  const AuthUser({
    required this.name,
    required this.email,
  });

  final String name;
  final String email;

  Map<String, String> toJson() => {'name': name, 'email': email};

  static AuthUser? fromJson(Map<String, dynamic> map) {
    final name = map['name'];
    final email = map['email'];
    if (name is String && email is String && email.isNotEmpty) {
      return AuthUser(name: name, email: email);
    }
    return null;
  }
}

/// Result returned by authentication operations.
class AuthResult {
  const AuthResult._({
    required this.success,
    this.user,
    this.errorMessage,
  });

  const AuthResult.ok(AuthUser user) : this._(success: true, user: user);
  const AuthResult.fail(String message) : this._(success: false, errorMessage: message);

  final bool success;
  final AuthUser? user;
  final String? errorMessage;
}

/// Shared input validators for login and registration forms.
abstract final class AuthValidators {
  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );
  static final RegExp _upperRegex = RegExp(r'[A-Z]');
  static final RegExp _lowerRegex = RegExp(r'[a-z]');
  static final RegExp _digitRegex = RegExp(r'\d');
  static final RegExp _specialRegex = RegExp(r'[^A-Za-z0-9]');

  static String? validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Please enter your full name.';
    if (trimmed.length < 2) return 'Name must be at least 2 characters.';
    if (trimmed.length > 80) return 'Name must be 80 characters or fewer.';
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Please enter your email address.';
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address (e.g. name@example.com).';
    }
    return null;
  }

  static String? validateLoginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Please enter your password.';
    if (value.length < 8) return 'Password must be at least 8 characters.';
    return null;
  }

  static String? validateNewPassword(String? value) {
    if (value == null || value.isEmpty) return 'Please create a password.';
    if (value.length < 8) return 'Use at least 8 characters.';
    if (!_upperRegex.hasMatch(value)) return 'Include at least one uppercase letter.';
    if (!_lowerRegex.hasMatch(value)) return 'Include at least one lowercase letter.';
    if (!_digitRegex.hasMatch(value)) return 'Include at least one number.';
    if (!_specialRegex.hasMatch(value)) return 'Include at least one symbol (e.g. !@#\$).';
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Please confirm your password.';
    if (value != password) return 'Passwords do not match.';
    return null;
  }

  /// Returns a password strength score from 0 (empty) to 4 (strong).
  static int passwordStrength(String value) {
    if (value.isEmpty) return 0;
    var score = 0;
    if (value.length >= 8) score++;
    if (_upperRegex.hasMatch(value) && _lowerRegex.hasMatch(value)) score++;
    if (_digitRegex.hasMatch(value)) score++;
    if (_specialRegex.hasMatch(value)) score++;
    return score;
  }

  static bool hasMinLength(String value) => value.length >= 8;
  static bool hasUpperAndLower(String value) =>
      _upperRegex.hasMatch(value) && _lowerRegex.hasMatch(value);
  static bool hasDigit(String value) => _digitRegex.hasMatch(value);
  static bool hasSymbol(String value) => _specialRegex.hasMatch(value);
}

/// Local offline-first authentication service demonstrating secure practices:
/// - Per-user random cryptographic salt (`Random.secure()`)
/// - Iterative salted digest (never stores plaintext passwords)
/// - Constant-time digest comparison
/// - Generic login errors to avoid account enumeration
/// - Rate limiting / temporary lockout after repeated failed attempts
/// - Clean session removal on logout
///
/// NOTE: For production apps, replace local storage with a server-side auth
/// provider over HTTPS using Argon2id/scrypt/bcrypt and store short-lived
/// session tokens in platform secure storage (Keystore / Keychain).
class AuthService {
  AuthService({
    this.maxFailedAttempts = 5,
    this.lockoutDuration = const Duration(seconds: 30),
  });

  static const _usersKey = 'hearmore_auth_users_v1';
  static const _sessionKey = 'hearmore_auth_session_v1';
  static const _hashRounds = 1200;

  final int maxFailedAttempts;
  final Duration lockoutDuration;

  final Map<String, Map<String, String>> _memoryUsers = {};
  AuthUser? _memorySession;
  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawUsers = prefs.getString(_usersKey);
      if (rawUsers != null && rawUsers.isNotEmpty) {
        final decoded = jsonDecode(rawUsers);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is Map) {
              _memoryUsers[entry.key] = Map<String, String>.from(
                entry.value as Map,
              );
            }
          }
        }
      }
      final rawSession = prefs.getString(_sessionKey);
      if (rawSession != null && rawSession.isNotEmpty) {
        final decoded = jsonDecode(rawSession);
        if (decoded is Map<String, dynamic>) {
          _memorySession = AuthUser.fromJson(decoded);
        }
      }
    } catch (_) {
      // Fallback to in-memory storage if platform preferences are unavailable.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_usersKey, jsonEncode(_memoryUsers));
      if (_memorySession == null) {
        await prefs.remove(_sessionKey);
      } else {
        await prefs.setString(_sessionKey, jsonEncode(_memorySession!.toJson()));
      }
    } catch (_) {
      // Keep running in memory if persistence fails in test/restricted context.
    }
  }

  Future<AuthUser?> currentUser() async {
    await _ensureLoaded();
    return _memorySession;
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    await _ensureLoaded();

    final nameErr = AuthValidators.validateName(name);
    if (nameErr != null) return AuthResult.fail(nameErr);

    final emailErr = AuthValidators.validateEmail(email);
    if (emailErr != null) return AuthResult.fail(emailErr);

    final passErr = AuthValidators.validateNewPassword(password);
    if (passErr != null) return AuthResult.fail(passErr);

    final confirmErr = AuthValidators.validateConfirmPassword(confirmPassword, password);
    if (confirmErr != null) return AuthResult.fail(confirmErr);

    final normalizedEmail = email.trim().toLowerCase();
    if (_memoryUsers.containsKey(normalizedEmail)) {
      return const AuthResult.fail('Unable to create account with this email.');
    }

    final salt = _generateSalt(16);
    final hash = _deriveDigest(password, salt);

    _memoryUsers[normalizedEmail] = {
      'name': name.trim(),
      'email': normalizedEmail,
      'salt': base64UrlEncode(salt),
      'hash': hash,
    };

    final user = AuthUser(name: name.trim(), email: normalizedEmail);
    _memorySession = user;
    _failedAttempts = 0;
    _lockedUntil = null;
    await _persist();
    return AuthResult.ok(user);
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    await _ensureLoaded();

    final now = DateTime.now();
    if (_lockedUntil != null && now.isBefore(_lockedUntil!)) {
      final remaining = _lockedUntil!.difference(now).inSeconds.clamp(1, 999);
      return AuthResult.fail(
        'Too many attempts. Please wait ${remaining}s before trying again.',
      );
    }

    final emailErr = AuthValidators.validateEmail(email);
    if (emailErr != null) return AuthResult.fail(emailErr);

    final passErr = AuthValidators.validateLoginPassword(password);
    if (passErr != null) return AuthResult.fail(passErr);

    final normalizedEmail = email.trim().toLowerCase();
    final record = _memoryUsers[normalizedEmail];

    if (record == null) {
      _recordFailure();
      return const AuthResult.fail('Invalid email or password.');
    }

    final saltB64 = record['salt'];
    final storedHash = record['hash'];
    if (saltB64 == null || storedHash == null) {
      _recordFailure();
      return const AuthResult.fail('Invalid email or password.');
    }

    final salt = base64Url.decode(saltB64);
    final candidateHash = _deriveDigest(password, salt);

    if (!_constantTimeEquals(candidateHash, storedHash)) {
      _recordFailure();
      return const AuthResult.fail('Invalid email or password.');
    }

    _failedAttempts = 0;
    _lockedUntil = null;
    final user = AuthUser(
      name: record['name'] ?? 'HearMore User',
      email: normalizedEmail,
    );
    _memorySession = user;
    await _persist();
    return AuthResult.ok(user);
  }

  Future<void> logout() async {
    await _ensureLoaded();
    _memorySession = null;
    await _persist();
  }

  void _recordFailure() {
    _failedAttempts++;
    if (_failedAttempts >= maxFailedAttempts) {
      _lockedUntil = DateTime.now().add(lockoutDuration);
      _failedAttempts = 0;
    }
  }

  List<int> _generateSalt(int length) {
    final rng = Random.secure();
    return List<int>.generate(length, (_) => rng.nextInt(256));
  }

  /// Iterative salted byte-mixing digest (no third-party crypto dependency).
  /// Produces a fixed 32-byte base64url digest.
  String _deriveDigest(String password, List<int> salt) {
    final input = utf8.encode(password);
    final state = List<int>.filled(32, 0);
    for (var i = 0; i < 32; i++) {
      state[i] = (salt[i % salt.length] ^ ((i * 31 + 17) & 0xFF)) & 0xFF;
    }
    for (var round = 0; round < _hashRounds; round++) {
      for (var i = 0; i < input.length; i++) {
        final idx = (i + round) & 31;
        final prev = state[(idx + 31) & 31];
        final mixed = (state[idx] + input[i] + salt[idx % salt.length] + prev + round) & 0xFF;
        state[idx] = ((mixed << 3) | (mixed >> 5)) & 0xFF;
      }
      for (var i = 0; i < 32; i++) {
        state[i] = (state[i] ^ state[(i + 7) & 31] ^ ((state[(i + 13) & 31] + i) & 0xFF)) & 0xFF;
      }
    }
    return base64UrlEncode(state);
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
