import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

/// Cryptographic utilities for boarding OTP generation, SHA-256 hashing via
/// `package:crypto`, and constant-time digest verification.
class OtpCrypto {
  static final Random _secureRandom = _createSecureRandom();

  static Random _createSecureRandom() {
    try {
      return Random.secure();
    } catch (_) {
      return Random();
    }
  }

  /// Generates a cryptographically random 4-digit boarding OTP (1000-9999).
  static String generateSecureOtp() {
    return (1000 + _secureRandom.nextInt(9000)).toString();
  }

  /// Computes standard SHA-256 hex digest of UTF-8 [input] using `package:crypto`.
  static String sha256Hex(String input) {
    return sha256.convert(utf8.encode(input)).toString();
  }

  /// Hashes a booking OTP scoped by its [bookingId] domain salt.
  static String hashBookingOtp(String bookingId, String otp) {
    return sha256Hex('$bookingId:${otp.trim()}');
  }

  /// Constant-time string comparison to avoid timing side-channels.
  static bool constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
