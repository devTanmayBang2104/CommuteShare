import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../utils/platform_storage.dart';

enum MutationStatus {
  pending,
  processing,
  failed,
  completed,
}

class OutboxMutation {
  final String id;
  final String type; // e.g. 'create_booking', 'cancel_booking', 'post_ride', 'update_ride_status', 'book_seats'
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  int retryCount;
  MutationStatus status;

  OutboxMutation({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.retryCount = 0,
    this.status = MutationStatus.pending,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type,
        'payload': payload,
        'createdAt': createdAt.toIso8601String(),
        'retryCount': retryCount,
        'status': status.name,
      };

  factory OutboxMutation.fromMap(Map<String, dynamic> map) => OutboxMutation(
        id: map['id'] as String,
        type: map['type'] as String,
        payload: Map<String, dynamic>.from(map['payload'] as Map),
        createdAt: DateTime.parse(map['createdAt'] as String),
        retryCount: map['retryCount'] as int? ?? 0,
        status: MutationStatus.values.firstWhere(
          (s) => s.name == map['status'],
          orElse: () => MutationStatus.pending,
        ),
      );
}

typedef MutationDispatcher = Future<bool> Function(OutboxMutation mutation);

/// Client-side Transactional Outbox (Write-Ahead Log) for eventual consistency
/// across intermittent highway connectivity dead zones.
class OfflineOutboxQueue {
  static const String _storageKey = 'cs_outbox_mutations';
  static final OfflineOutboxQueue _instance = OfflineOutboxQueue._internal();
  factory OfflineOutboxQueue() => _instance;
  OfflineOutboxQueue._internal() {
    _loadQueue();
  }

  final List<OutboxMutation> _queue = [];
  bool _isProcessing = false;

  List<OutboxMutation> get pendingMutations =>
      List.unmodifiable(_queue.where((m) => m.status == MutationStatus.pending));

  int get queueLength => _queue.length;

  /// Hydrates persisted mutations from SharedPreferences on non-web platforms.
  Future<void> hydrateFromDisk() async {
    if (kIsWeb) {
      _loadQueue();
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> list = jsonDecode(raw);
        for (final item in list) {
          final m = OutboxMutation.fromMap(Map<String, dynamic>.from(item));
          if (!_queue.any((existing) => existing.id == m.id)) {
            _queue.add(m);
          }
        }
      }
    } catch (_) {}
  }

  /// Enqueue a mutation to durable persistent storage (Write-Ahead Log).
  Future<OutboxMutation> enqueue({
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    final mutation = OutboxMutation(
      id: const Uuid().v4(),
      type: type,
      payload: payload,
      createdAt: DateTime.now(),
    );
    _queue.add(mutation);
    _persistQueue();
    return mutation;
  }

  /// Process all pending mutations in strict FIFO order using [dispatcher].
  Future<int> processQueue(MutationDispatcher dispatcher) async {
    if (_isProcessing) return 0;
    _isProcessing = true;
    int processedCount = 0;

    try {
      final pendingList = List<OutboxMutation>.from(
        _queue.where((m) => m.status == MutationStatus.pending),
      );

      for (final mutation in pendingList) {
        mutation.status = MutationStatus.processing;
        _persistQueue();

        try {
          final success = await dispatcher(mutation);
          if (success) {
            mutation.status = MutationStatus.completed;
            _queue.removeWhere((m) => m.id == mutation.id);
            processedCount++;
          } else {
            mutation.retryCount++;
            mutation.status = mutation.retryCount >= 5
                ? MutationStatus.failed
                : MutationStatus.pending;
          }
        } catch (_) {
          mutation.retryCount++;
          mutation.status = mutation.retryCount >= 5
              ? MutationStatus.failed
              : MutationStatus.pending;
        }
        _persistQueue();
      }
    } finally {
      _isProcessing = false;
    }
    return processedCount;
  }

  void _persistQueue() {
    try {
      final raw = jsonEncode(_queue.map((m) => m.toMap()).toList());
      if (kIsWeb) {
        PlatformStorage.setItem(_storageKey, raw);
      } else {
        SharedPreferences.getInstance().then((prefs) {
          prefs.setString(_storageKey, raw);
        }).catchError((_) {});
      }
    } catch (_) {}
  }

  void _loadQueue() {
    if (!kIsWeb) return;
    try {
      final raw = PlatformStorage.getItem(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> list = jsonDecode(raw);
        _queue.clear();
        for (final item in list) {
          _queue.add(OutboxMutation.fromMap(Map<String, dynamic>.from(item)));
        }
      }
    } catch (_) {}
  }

  void clear() {
    _queue.clear();
    if (kIsWeb) {
      PlatformStorage.removeItem(_storageKey);
    } else {
      SharedPreferences.getInstance().then((prefs) {
        prefs.remove(_storageKey);
      }).catchError((_) {});
    }
  }
}
