import 'dart:async';
import 'dart:math';

/// Represents the state of the Circuit Breaker pattern.
enum CircuitState {
  closed,   // Normal execution: requests pass through.
  open,     // Tripped: requests fail immediately to prevent cascading failure.
  halfOpen, // Canary trial: allows a test probe to determine if dependency recovered.
}

/// A production-grade Circuit Breaker with Canary Probing, Timeout Reset,
/// and metrics collection for distributed microservices and REST backends.
class CircuitBreaker {
  final String name;
  final int failureThreshold;
  final Duration resetTimeout;
  final int halfOpenSuccessThreshold;

  CircuitState _state = CircuitState.closed;
  int _consecutiveFailures = 0;
  int _consecutiveSuccesses = 0;
  DateTime? _lastFailureTime;
  DateTime? _lastStateChange;

  CircuitBreaker({
    required this.name,
    this.failureThreshold = 3,
    this.resetTimeout = const Duration(seconds: 15),
    this.halfOpenSuccessThreshold = 2,
  }) {
    _lastStateChange = DateTime.now();
  }

  CircuitState get state {
    // If OPEN and reset timeout expired, transition to HALF-OPEN for canary trial
    if (_state == CircuitState.open && _lastFailureTime != null) {
      if (DateTime.now().difference(_lastFailureTime!) >= resetTimeout) {
        _transitionTo(CircuitState.halfOpen);
      }
    }
    return _state;
  }

  int get failureCount => _consecutiveFailures;
  DateTime? get lastFailureTime => _lastFailureTime;
  DateTime? get lastStateChange => _lastStateChange;

  void _transitionTo(CircuitState newState) {
    _state = newState;
    _lastStateChange = DateTime.now();
    if (newState == CircuitState.halfOpen) {
      _consecutiveSuccesses = 0;
    } else if (newState == CircuitState.closed) {
      _consecutiveFailures = 0;
      _consecutiveSuccesses = 0;
    }
  }

  /// Executes [action] protected by this circuit breaker.
  /// If the circuit is OPEN, immediately executes [fallback] or throws [CircuitBreakerOpenException].
  Future<T> execute<T>(
    Future<T> Function() action, {
    Future<T> Function()? fallback,
  }) async {
    final currentState = state;

    if (currentState == CircuitState.open) {
      if (fallback != null) {
        return await fallback();
      }
      throw CircuitBreakerOpenException(
        'Circuit Breaker "$name" is OPEN. Request rejected to protect upstream dependency.',
      );
    }

    try {
      final result = await action();
      _onSuccess();
      return result;
    } catch (e) {
      _onFailure();
      if (fallback != null) {
        return await fallback();
      }
      rethrow;
    }
  }

  void _onSuccess() {
    if (_state == CircuitState.halfOpen) {
      _consecutiveSuccesses++;
      if (_consecutiveSuccesses >= halfOpenSuccessThreshold) {
        _transitionTo(CircuitState.closed);
      }
    } else if (_state == CircuitState.closed) {
      _consecutiveFailures = 0;
    }
  }

  void _onFailure() {
    _lastFailureTime = DateTime.now();
    if (_state == CircuitState.halfOpen) {
      // Canary failed; trip back to OPEN immediately
      _transitionTo(CircuitState.open);
    } else if (_state == CircuitState.closed) {
      _consecutiveFailures++;
      if (_consecutiveFailures >= failureThreshold) {
        _transitionTo(CircuitState.open);
      }
    }
  }

  /// Manually reset circuit to closed (useful for testing & admin operations).
  void reset() {
    _transitionTo(CircuitState.closed);
  }
}

class CircuitBreakerOpenException implements Exception {
  final String message;
  CircuitBreakerOpenException(this.message);

  @override
  String toString() => 'CircuitBreakerOpenException: $message';
}

/// Exponential Backoff with Full Randomized Jitter to prevent thundering herds.
class RetryPolicy {
  final int maxRetries;
  final Duration baseDelay;
  final Duration maxDelay;
  final Random _random;

  RetryPolicy({
    this.maxRetries = 3,
    this.baseDelay = const Duration(milliseconds: 200),
    this.maxDelay = const Duration(seconds: 4),
    Random? random,
  }) : _random = random ?? Random();

  /// Calculates delay for [attempt] (0-indexed) using the Full Jitter algorithm:
  /// delay = Uniform_Random(0, Min(maxDelay, baseDelay * 2^attempt))
  Duration calculateDelay(int attempt) {
    final multiplier = pow(2, attempt).toDouble();
    final calculatedMs = (baseDelay.inMilliseconds * multiplier).toInt();
    final cappedMs = min(maxDelay.inMilliseconds, calculatedMs);
    final jitteredMs = _random.nextInt(cappedMs > 0 ? cappedMs : 1);
    return Duration(milliseconds: jitteredMs);
  }

  /// Executes [action] with retry and jittered exponential backoff.
  Future<T> execute<T>(Future<T> Function() action) async {
    int attempt = 0;
    while (true) {
      try {
        return await action();
      } catch (e) {
        attempt++;
        if (attempt > maxRetries) rethrow;
        final delay = calculateDelay(attempt - 1);
        await Future.delayed(delay);
      }
    }
  }
}
