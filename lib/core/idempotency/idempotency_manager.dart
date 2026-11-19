import 'dart:async';
import 'package:uuid/uuid.dart';

enum IdempotencyStatus {
  inProgress,
  completed,
  failed,
}

class IdempotencyRecord<T> {
  final String key;
  final IdempotencyStatus status;
  final T? result;
  final dynamic error;
  final DateTime createdAt;
  final DateTime expiresAt;

  IdempotencyRecord({
    required this.key,
    required this.status,
    this.result,
    this.error,
    required this.createdAt,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Production-Grade Idempotency Controller for preventing double-bookings,
/// race-condition seat decrements, and duplicate payments.
class IdempotencyManager {
  static final IdempotencyManager _instance = IdempotencyManager._internal();
  factory IdempotencyManager() => _instance;
  IdempotencyManager._internal();

  final Map<String, IdempotencyRecord<dynamic>> _store = {};

  /// Generates a globally unique Idempotency Key (UUID v4).
  static String generateKey() => const Uuid().v4();

  /// Executes [operation] protected by [idempotencyKey].
  ///
  /// - If [idempotencyKey] was previously processed and is still within [ttl],
  ///   returns the cached [T] result directly without executing [operation] again.
  /// - If another identical operation with the same key is currently [inProgress],
  ///   throws [DuplicateRequestException] to block concurrent race conditions.
  Future<T> execute<T>({
    required String idempotencyKey,
    required Future<T> Function() operation,
    Duration ttl = const Duration(minutes: 10),
  }) async {
    _cleanExpired();

    final existing = _store[idempotencyKey];
    if (existing != null && !existing.isExpired) {
      if (existing.status == IdempotencyStatus.completed) {
        return existing.result as T;
      } else if (existing.status == IdempotencyStatus.inProgress) {
        throw DuplicateRequestException(
          'An operation with idempotency key "$idempotencyKey" is currently in-flight. Duplicate execution rejected.',
        );
      }
    }

    // Mark as in progress
    final now = DateTime.now();
    _store[idempotencyKey] = IdempotencyRecord<T>(
      key: idempotencyKey,
      status: IdempotencyStatus.inProgress,
      createdAt: now,
      expiresAt: now.add(ttl),
    );

    try {
      final result = await operation();
      _store[idempotencyKey] = IdempotencyRecord<T>(
        key: idempotencyKey,
        status: IdempotencyStatus.completed,
        result: result,
        createdAt: now,
        expiresAt: now.add(ttl),
      );
      return result;
    } catch (e) {
      _store[idempotencyKey] = IdempotencyRecord<T>(
        key: idempotencyKey,
        status: IdempotencyStatus.failed,
        error: e,
        createdAt: now,
        expiresAt: now.add(const Duration(seconds: 30)), // Shorter retention for failures
      );
      rethrow;
    }
  }

  bool hasKey(String key) {
    _cleanExpired();
    final rec = _store[key];
    return rec != null && !rec.isExpired;
  }

  void clear() {
    _store.clear();
  }

  void _cleanExpired() {
    final now = DateTime.now();
    _store.removeWhere((_, record) => now.isAfter(record.expiresAt));
  }
}

class DuplicateRequestException implements Exception {
  final String message;
  DuplicateRequestException(this.message);

  @override
  String toString() => 'DuplicateRequestException: $message';
}
