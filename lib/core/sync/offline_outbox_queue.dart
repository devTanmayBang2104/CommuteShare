import 'dart:async';
import 'dart:convert';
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
  final String type; // e.g. 'book_seat', 'cancel_booking', 'update_ride_status', 'verify_otp'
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

/// Transactional Outbox Pattern for guaranteed eventual consistency
/// across intermittent mobile/highway connectivity dead zones.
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

  /// Enqueue a mutation to durable persistent storage (Write-Ahead Log)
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
      PlatformStorage.setItem(_storageKey, raw);
    } catch (_) {}
  }

  void _loadQueue() {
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
    PlatformStorage.removeItem(_storageKey);
  }
}
