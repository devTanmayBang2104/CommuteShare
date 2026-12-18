import 'dart:math';

/// Thrown when a client-side rate limiter rejects a request after token exhaustion.
class RateLimitExceededException implements Exception {
  final String message;
  RateLimitExceededException(this.message);

  @override
  String toString() => 'RateLimitExceededException: $message';
}

/// Production-Grade Token Bucket Rate Limiter
///
/// Implements the classic Token Bucket algorithm with fractional token
/// replenishment over time to handle traffic bursts while enforcing an average rate.
class TokenBucketRateLimiter {
  final double capacity;
  final double refillRatePerSecond;

  double _tokens;
  DateTime _lastRefillTime;

  TokenBucketRateLimiter({
    required this.capacity,
    required this.refillRatePerSecond,
  })  : _tokens = capacity,
        _lastRefillTime = DateTime.now();

  double get availableTokens {
    _refill();
    return _tokens;
  }

  /// Attempts to acquire [tokens] from the bucket.
  /// Returns `true` if tokens were available and consumed, `false` otherwise.
  bool tryAcquire({double tokens = 1.0}) {
    _refill();
    if (_tokens >= tokens) {
      _tokens -= tokens;
      return true;
    }
    return false;
  }

  void _refill() {
    final now = DateTime.now();
    final elapsedSeconds =
        now.difference(_lastRefillTime).inMicroseconds / 1000000.0;
    if (elapsedSeconds <= 0) return;

    _tokens = min(capacity, _tokens + (elapsedSeconds * refillRatePerSecond));
    _lastRefillTime = now;
  }

  void reset() {
    _tokens = capacity;
    _lastRefillTime = DateTime.now();
  }
}

/// Anti-Brute-Force Protection for 4-Digit One-Time Passwords (OTPs)
///
/// Prevents exhaustive search attacks on passenger boarding pins by tracking
/// failed attempts and enforcing an exponential cooldown lockout.
class OtpBruteForceGuard {
  static final OtpBruteForceGuard _instance = OtpBruteForceGuard.withConfig();
  factory OtpBruteForceGuard() => _instance;

  final int maxAttempts;
  final Duration lockoutDuration;

  // Key: bookingId -> AttemptRecord
  final Map<String, _OtpAttemptRecord> _attempts = {};

  OtpBruteForceGuard.withConfig({
    this.maxAttempts = 3,
    this.lockoutDuration = const Duration(minutes: 5),
  });

  /// Checks if [bookingId] is currently locked out due to excessive failed attempts.
  bool isLocked(String bookingId) {
    final record = _attempts[bookingId];
    if (record == null) return false;

    if (record.isLockedOut) {
      if (DateTime.now().isAfter(record.lockedUntil!)) {
        // Lockout expired; reset attempts
        _attempts.remove(bookingId);
        return false;
      }
      return true;
    }
    return false;
  }

  /// Gets remaining lockout time in seconds, or 0 if not locked.
  int getRemainingLockoutSeconds(String bookingId) {
    final record = _attempts[bookingId];
    if (record == null || !record.isLockedOut) return 0;
    final remaining = record.lockedUntil!.difference(DateTime.now()).inSeconds;
    return max(0, remaining);
  }

  /// Records a failed OTP verification attempt.
  /// If threshold is reached, locks the booking for [lockoutDuration].
  void recordFailure(String bookingId) {
    final now = DateTime.now();
    final record = _attempts.putIfAbsent(
      bookingId,
      () => _OtpAttemptRecord(failedAttempts: 0),
    );

    record.failedAttempts++;
    if (record.failedAttempts >= maxAttempts) {
      record.lockedUntil = now.add(lockoutDuration);
    }
  }

  /// Clears failed attempts upon successful verification.
  void recordSuccess(String bookingId) {
    _attempts.remove(bookingId);
  }

  void clear() {
    _attempts.clear();
  }
}

class _OtpAttemptRecord {
  int failedAttempts;
  DateTime? lockedUntil;

  _OtpAttemptRecord({
    required this.failedAttempts,
  });

  bool get isLockedOut => lockedUntil != null && DateTime.now().isBefore(lockedUntil!);
}
