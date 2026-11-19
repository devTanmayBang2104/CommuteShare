import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/core/system_design.dart';
import 'package:commute_share/models/booking_model.dart';
import 'package:commute_share/services/booking_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // =========================================================================
  // 1. RESILIENCE: CIRCUIT BREAKER & JITTERED RETRY POLICY
  // =========================================================================
  group('1. Resilience: Circuit Breaker & Jittered Retry Policy', () {
    test('Circuit breaker starts in CLOSED state and passes requests', () async {
      final cb = CircuitBreaker(
        name: 'test_service',
        failureThreshold: 2,
        resetTimeout: const Duration(milliseconds: 50),
      );
      expect(cb.state, equals(CircuitState.closed));

      final result = await cb.execute(() async => 'success_data');
      expect(result, equals('success_data'));
      expect(cb.failureCount, equals(0));
    });

    test('Circuit breaker trips to OPEN after threshold failures and executes fallback', () async {
      final cb = CircuitBreaker(
        name: 'test_upstream',
        failureThreshold: 2,
        resetTimeout: const Duration(milliseconds: 100),
      );

      // Failure 1
      try {
        await cb.execute(() async => throw Exception('503 Service Unavailable'));
      } catch (_) {}
      expect(cb.state, equals(CircuitState.closed));
      expect(cb.failureCount, equals(1));

      // Failure 2 -> Trips to OPEN
      try {
        await cb.execute(() async => throw Exception('503 Service Unavailable'));
      } catch (_) {}
      expect(cb.state, equals(CircuitState.open));

      // In OPEN state, fallback executes immediately without invoking upstream
      final fallbackResult = await cb.execute(
        () async => throw Exception('Should not be called!'),
        fallback: () async => 'cached_fallback_data',
      );
      expect(fallbackResult, equals('cached_fallback_data'));
    });

    test('Circuit breaker transitions to HALF-OPEN after reset timeout and recovers to CLOSED', () async {
      final cb = CircuitBreaker(
        name: 'test_recovery',
        failureThreshold: 1,
        resetTimeout: const Duration(milliseconds: 30),
        halfOpenSuccessThreshold: 2,
      );

      // Trip to OPEN
      try {
        await cb.execute(() async => throw Exception('Fail'));
      } catch (_) {}
      expect(cb.state, equals(CircuitState.open));

      // Wait for reset timeout
      await Future.delayed(const Duration(milliseconds: 40));
      expect(cb.state, equals(CircuitState.halfOpen));

      // Canary 1
      await cb.execute(() async => 'canary_1');
      expect(cb.state, equals(CircuitState.halfOpen));

      // Canary 2 -> Recovers to CLOSED
      await cb.execute(() async => 'canary_2');
      expect(cb.state, equals(CircuitState.closed));
    });

    test('RetryPolicy calculateDelay produces valid jitter within exponential bounds', () {
      final retry = RetryPolicy(
        maxRetries: 3,
        baseDelay: const Duration(milliseconds: 100),
        maxDelay: const Duration(milliseconds: 1000),
      );

      for (int attempt = 0; attempt < 5; attempt++) {
        final delay = retry.calculateDelay(attempt);
        expect(delay.inMilliseconds >= 0, isTrue);
        expect(delay.inMilliseconds <= 1000, isTrue);
      }
    });
  });

  // =========================================================================
  // 2. DATA INTEGRITY: IDEMPOTENCY MANAGER & CONCURRENCY CONTROL
  // =========================================================================
  group('2. Data Integrity: Idempotency Manager & Anti-Double-Booking', () {
    late IdempotencyManager idempotency;

    setUp(() {
      idempotency = IdempotencyManager();
      idempotency.clear();
    });

    test('Re-transmission with identical Idempotency-Key returns cached response without side effects', () async {
      int executionCount = 0;
      const key = 'idem_booking_tx_123';

      Future<Map<String, dynamic>> bookSeat() async {
        executionCount++;
        return {'status': 'confirmed', 'seat': 1, 'tx': 'TX_999'};
      }

      // First attempt
      final res1 = await idempotency.execute(idempotencyKey: key, operation: bookSeat);
      expect(res1['status'], equals('confirmed'));
      expect(executionCount, equals(1));

      // Second attempt (simulating network retry of the same booking request)
      final res2 = await idempotency.execute(idempotencyKey: key, operation: bookSeat);
      expect(res2['status'], equals('confirmed'));
      expect(res2['tx'], equals('TX_999'));
      // Execution count MUST remain 1 (zero double-booking side effects)
      expect(executionCount, equals(1));
    });

    test('Rejects concurrent requests using the same in-flight Idempotency-Key', () async {
      const key = 'idem_race_key';

      // Launch slow operation
      final future1 = idempotency.execute(
        idempotencyKey: key,
        operation: () async {
          await Future.delayed(const Duration(milliseconds: 50));
          return 'done';
        },
      );

      // Concurrent request with same key before future1 completes must throw DuplicateRequestException
      expect(
        () => idempotency.execute(
          idempotencyKey: key,
          operation: () async => 'should_fail',
        ),
        throwsA(isA<DuplicateRequestException>()),
      );

      final r1 = await future1;
      expect(r1, equals('done'));
    });
  });

  // =========================================================================
  // 3. PERFORMANCE: MULTI-TIER CACHE (L1 MEMORY + CACHE-ASIDE)
  // =========================================================================
  group('3. Performance: Multi-Tier Cache & Cache-Aside Invalidation', () {
    test('Cache-aside pattern serves L1 hit on subsequent reads without hitting fetcher', () async {
      final cache = TieredCacheManager<String>(
        namespace: 'test_search',
        defaultTtl: const Duration(seconds: 10),
      );

      int dbHits = 0;
      Future<String> searchDb(String query) async {
        dbHits++;
        return 'Result for $query';
      }

      // 1. Initial read (cache miss)
      final val1 = await cache.getOrFetch('mumbai_pune', () => searchDb('mumbai_pune'));
      expect(val1, equals('Result for mumbai_pune'));
      expect(dbHits, equals(1));
      expect(cache.misses, equals(1));
      expect(cache.l1Hits, equals(0));

      // 2. Subsequent read (L1 cache hit)
      final val2 = await cache.getOrFetch('mumbai_pune', () => searchDb('mumbai_pune'));
      expect(val2, equals('Result for mumbai_pune'));
      expect(dbHits, equals(1)); // Fetcher not called!
      expect(cache.l1Hits, equals(1));
    });

    test('Cache invalidation forces fresh fetch on next query', () async {
      final cache = TieredCacheManager<String>(
        namespace: 'test_invalidate',
        defaultTtl: const Duration(seconds: 10),
      );

      int fetchCount = 0;
      await cache.getOrFetch('route_1', () async => 'data_${++fetchCount}');
      expect(fetchCount, equals(1));

      // Invalidate key (e.g. when seat is booked)
      cache.invalidate('route_1');

      // Next query fetches fresh data
      final fresh = await cache.getOrFetch('route_1', () async => 'data_${++fetchCount}');
      expect(fresh, equals('data_2'));
      expect(fetchCount, equals(2));
    });
  });

  // =========================================================================
  // 4. EVENTUAL CONSISTENCY: TRANSACTIONAL OFFLINE OUTBOX QUEUE
  // =========================================================================
  group('4. Eventual Consistency: Transactional Offline Outbox Queue', () {
    late OfflineOutboxQueue outbox;

    setUp(() {
      outbox = OfflineOutboxQueue();
      outbox.clear();
    });

    test('Enqueues mutations and drains in strict FIFO sequence with dispatcher', () async {
      await outbox.enqueue(
        type: 'book_seat',
        payload: {'rideId': 'r1', 'seats': 1},
      );
      await outbox.enqueue(
        type: 'verify_otp',
        payload: {'bookingId': 'b1', 'otp': '1234'},
      );

      expect(outbox.queueLength, equals(2));
      expect(outbox.pendingMutations.length, equals(2));

      final processedTypes = <String>[];
      final processedCount = await outbox.processQueue((mutation) async {
        processedTypes.add(mutation.type);
        return true;
      });

      expect(processedCount, equals(2));
      expect(processedTypes, equals(['book_seat', 'verify_otp']));
      expect(outbox.queueLength, equals(0));
    });

    test('Failed mutation retries and stays in queue for retry backoff', () async {
      await outbox.enqueue(
        type: 'start_trip',
        payload: {'rideId': 'r_offline'},
      );

      // Dispatcher simulates upstream network timeout
      final processedCount = await outbox.processQueue((_) async => false);
      expect(processedCount, equals(0));
      expect(outbox.queueLength, equals(1));
      expect(outbox.pendingMutations.first.retryCount, equals(1));
    });
  });

  // =========================================================================
  // 5. SECURITY & AVAILABILITY: TOKEN BUCKET & OTP BRUTE-FORCE GUARD
  // =========================================================================
  group('5. Security & Availability: Rate Limiting & Anti-Brute-Force', () {
    test('TokenBucketRateLimiter consumes burst capacity and rejects excess requests', () {
      final limiter = TokenBucketRateLimiter(
        capacity: 3,
        refillRatePerSecond: 1,
      );

      // Burst 3 tokens allowed
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isTrue);

      // 4th request rejected (bucket empty)
      expect(limiter.tryAcquire(), isFalse);
    });

    test('OtpBruteForceGuard enforces lockout after 3 consecutive failed attempts', () {
      final guard = OtpBruteForceGuard.withConfig(
        maxAttempts: 3,
        lockoutDuration: const Duration(seconds: 10),
      );
      const bId = 'b_secure_test';

      expect(guard.isLocked(bId), isFalse);

      // Fail 1 & 2
      guard.recordFailure(bId);
      expect(guard.isLocked(bId), isFalse);
      guard.recordFailure(bId);
      expect(guard.isLocked(bId), isFalse);

      // Fail 3 -> Trips lockout
      guard.recordFailure(bId);
      expect(guard.isLocked(bId), isTrue);
      expect(guard.getRemainingLockoutSeconds(bId), greaterThan(0));

      // BookingService verifyBookingOtp throws OtpLockedException during lockout
      final bookingService = BookingService();
      bookingService.otpGuard.recordFailure('b_service_guard');
      bookingService.otpGuard.recordFailure('b_service_guard');
      bookingService.otpGuard.recordFailure('b_service_guard');

      final dummyBooking = BookingModel(
        bookingId: 'b_service_guard',
        rideId: 'r1',
        driverId: 'd1',
        driverName: 'Driver',
        passengerId: 'p1',
        passengerName: 'Passenger',
        passengerPhone: '+91 9876543210',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now(),
        seatsBooked: 1,
        totalPrice: 250,
        status: 'confirmed',
        bookedAt: DateTime.now(),
        otp: '4321',
      );

      expect(
        () => bookingService.verifyBookingOtp(dummyBooking, '4321'),
        throwsA(isA<OtpLockedException>()),
      );
    });
  });
}
