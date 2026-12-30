import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Result of verifying a PIN against stored hash/salt.
class PinVerifyResult {
  final bool isValid;
  final bool needsMigration;

  const PinVerifyResult({
    required this.isValid,
    this.needsMigration = false,
  });
}

/// Offline security helper for PIN lock and recovery code.
/// Never stores raw PINs or raw recovery codes; uses per-device random salt
/// with PBKDF2-HMAC-SHA256 (100,000 iterations).
class SecurityService {
  SecurityService._();

  static const int pbkdf2Iterations = 100000;
  static const int _legacyIterations = 4096;
  static const int _derivedKeyLength = 32; // 256-bit key
  static const String _pbkdf2Prefix = 'pbkdf2\$';

  static const String _recoveryAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static const int maxFreeAttempts = 5;

  static String generateSalt({int length = 16}) {
    final rng = Random.secure();
    final bytes = List<int>.generate(length, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  /// Generates a one-time human-readable recovery code like `A7K9-M2P4-X8Q3`.
  static String generateRecoveryCode() {
    final rng = Random.secure();
    String chunk() => List.generate(
          4,
          (_) => _recoveryAlphabet[rng.nextInt(_recoveryAlphabet.length)],
        ).join();
    return '${chunk()}-${chunk()}-${chunk()}';
  }

  /// Normalizes a user-entered recovery code (removes spaces/hyphens, uppercases).
  static String normalizeRecoveryCode(String input) {
    return input.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');
  }

  /// Computes RFC 2898 PBKDF2-HMAC-SHA256.
  static List<int> _pbkdf2HmacSha256({
    required List<int> password,
    required List<int> salt,
    required int iterations,
    required int keyLength,
  }) {
    final hmac = Hmac(sha256, password);
    const hashLen = 32; // SHA-256 output size in bytes
    final blocksNeeded = (keyLength + hashLen - 1) ~/ hashLen;
    final derived = BytesBuilder(copy: false);

    for (int blockIndex = 1; blockIndex <= blocksNeeded; blockIndex++) {
      final saltWithIndex = Uint8List(salt.length + 4);
      saltWithIndex.setAll(0, salt);
      saltWithIndex[salt.length] = (blockIndex >> 24) & 0xff;
      saltWithIndex[salt.length + 1] = (blockIndex >> 16) & 0xff;
      saltWithIndex[salt.length + 2] = (blockIndex >> 8) & 0xff;
      saltWithIndex[salt.length + 3] = blockIndex & 0xff;

      List<int> u = hmac.convert(saltWithIndex).bytes;
      final t = Uint8List.fromList(u);

      for (int i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (int j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      derived.add(t);
    }

    return derived.toBytes().sublist(0, keyLength);
  }

  /// Hashes a PIN using PBKDF2-HMAC-SHA256 and encodes format + iterations.
  static String hashPin(String pin, String salt, {int iterations = pbkdf2Iterations}) {
    final key = _pbkdf2HmacSha256(
      password: utf8.encode(pin),
      salt: utf8.encode(salt),
      iterations: iterations,
      keyLength: _derivedKeyLength,
    );
    return '$_pbkdf2Prefix$iterations\$${base64UrlEncode(key)}';
  }

  /// Legacy 4096-round SHA-256 hash kept only for migrating existing users.
  static String hashPinLegacy(String pin, String salt) {
    List<int> digest = utf8.encode('$salt:$pin');
    for (int i = 0; i < _legacyIterations; i++) {
      digest = sha256.convert([...digest, ...utf8.encode(salt)]).bytes;
    }
    return base64UrlEncode(digest);
  }

  static bool isPbkdf2Hash(String storedHash) {
    return storedHash.startsWith(_pbkdf2Prefix);
  }

  /// Verifies a PIN and reports whether a legacy hash should be upgraded to PBKDF2.
  static PinVerifyResult verifyPinDetailed(
    String pin,
    String salt,
    String expectedHash,
  ) {
    if (salt.isEmpty || expectedHash.isEmpty) {
      return const PinVerifyResult(isValid: false);
    }

    if (expectedHash.startsWith(_pbkdf2Prefix)) {
      final parts = expectedHash.split('\$');
      if (parts.length != 3) {
        return const PinVerifyResult(isValid: false);
      }
      final iterations = int.tryParse(parts[1]);
      if (iterations == null || iterations <= 0) {
        return const PinVerifyResult(isValid: false);
      }
      final actual = hashPin(pin, salt, iterations: iterations);
      final valid = _constantTimeEquals(actual, expectedHash);
      return PinVerifyResult(
        isValid: valid,
        needsMigration: valid && iterations < pbkdf2Iterations,
      );
    }

    // Legacy hash format -> verify and flag for migration on success.
    final legacyActual = hashPinLegacy(pin, salt);
    final valid = _constantTimeEquals(legacyActual, expectedHash);
    return PinVerifyResult(isValid: valid, needsMigration: valid);
  }

  /// Convenience boolean check matching the previous API.
  static bool verifyPin(String pin, String salt, String expectedHash) {
    return verifyPinDetailed(pin, salt, expectedHash).isValid;
  }

  static String hashRecoveryCode(String code, String salt) {
    final normalized = normalizeRecoveryCode(code);
    return hashPin(normalized, salt);
  }

  static bool verifyRecoveryCode(String input, String salt, String expectedHash) {
    final normalized = normalizeRecoveryCode(input);
    if (normalized.isEmpty || salt.isEmpty || expectedHash.isEmpty) {
      return false;
    }
    return verifyPinDetailed(normalized, salt, expectedHash).isValid;
  }

  // نسخ تعمل في Isolate منفصل حتى لا تتجمد الواجهة.
  static Future<String> hashPinAsync(String pin, String salt) =>
      Isolate.run(() => hashPin(pin, salt));

  static Future<String> hashRecoveryCodeAsync(String code, String salt) =>
      Isolate.run(() => hashRecoveryCode(code, salt));

  static Future<PinVerifyResult> verifyPinDetailedAsync(
    String pin,
    String salt,
    String expectedHash,
  ) =>
      Isolate.run(() => verifyPinDetailed(pin, salt, expectedHash));

  static Future<bool> verifyRecoveryCodeAsync(
    String input,
    String salt,
    String expectedHash,
  ) =>
      Isolate.run(() => verifyRecoveryCode(input, salt, expectedHash));

  /// Escalating lockout schedule after 5 consecutive failed attempts:
  /// 5th -> 30s, 6th -> 1m, 7th -> 5m, 8th+ -> 15m.
  static Duration lockoutDurationForAttempts(int failedAttempts) {
    if (failedAttempts < maxFreeAttempts) return Duration.zero;
    return switch (failedAttempts) {
      5 => const Duration(seconds: 30),
      6 => const Duration(minutes: 1),
      7 => const Duration(minutes: 5),
      _ => const Duration(minutes: 15),
    };
  }

  static bool isValidPinFormat(String pin) {
    return RegExp(r'^\d{4,6}$').hasMatch(pin);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
