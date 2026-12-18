import 'dart:async';
import 'package:flutter/widgets.dart';
import '../../services/booking_service.dart';
import '../../services/ride_service.dart';
import 'offline_outbox_queue.dart';

/// Coordinates automatic FIFO replay of [OfflineOutboxQueue] mutations across
/// [RideService] and [BookingService] on startup, app resume, and periodic intervals.
class OutboxSyncCoordinator with WidgetsBindingObserver {
  final RideService rideService;
  final BookingService bookingService;
  final OfflineOutboxQueue outboxQueue;

  Timer? _periodicTimer;
  bool _started = false;
  int _lastReplayedCount = 0;

  OutboxSyncCoordinator({
    required this.rideService,
    required this.bookingService,
    OfflineOutboxQueue? outboxQueue,
  }) : outboxQueue = outboxQueue ?? OfflineOutboxQueue();

  int get lastReplayedCount => _lastReplayedCount;

  /// Starts lifecycle observation and triggers initial outbox replay.
  void start({Duration replayInterval = const Duration(seconds: 30)}) {
    if (_started) return;
    _started = true;
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}

    // Replay immediately on startup/connect and periodically thereafter
    unawaited(replayPendingMutations());
    _periodicTimer = Timer.periodic(replayInterval, (_) {
      unawaited(replayPendingMutations());
    });
  }

  /// Replays all pending mutations in FIFO order across both services.
  Future<int> replayPendingMutations() async {
    await outboxQueue.hydrateFromDisk();
    if (outboxQueue.pendingMutations.isEmpty) {
      _lastReplayedCount = 0;
      return 0;
    }

    final count = await outboxQueue.processQueue((mutation) async {
      switch (mutation.type) {
        case 'post_ride':
        case 'update_ride_status':
          return rideService.replayMutation(mutation);
        case 'create_booking':
        case 'cancel_booking':
        case 'update_booking_status':
          return bookingService.replayMutation(mutation);
        default:
          return false;
      }
    });
    _lastReplayedCount = count;
    return count;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(replayPendingMutations());
    }
  }

  void dispose() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    if (_started) {
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
      _started = false;
    }
  }
}
