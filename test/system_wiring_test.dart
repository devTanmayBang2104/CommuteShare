import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:commute_share/core/system_design.dart';
import 'package:commute_share/models/booking_model.dart';
import 'package:commute_share/providers/ride_provider.dart';
import 'package:commute_share/services/auth_service.dart';
import 'package:commute_share/services/booking_service.dart';
import 'package:commute_share/services/mock_data.dart';
import 'package:commute_share/services/ride_service.dart';

BookingModel _sampleBooking({
  required String id,
  String rideId = 'ride-100',
  String driverId = 'drv-1',
  String passengerId = 'pax-1',
  String otp = '7391',
}) {
  return BookingModel(
    bookingId: id,
    rideId: rideId,
    driverId: driverId,
    passengerId: passengerId,
    passengerName: 'Test Passenger',
    passengerPhone: '+91 9876543210',
    driverName: 'Test Driver',
    originCity: 'Mumbai',
    destinationCity: 'Pune',
    departureTime: DateTime.now().add(const Duration(hours: 3)),
    seatsBooked: 1,
    totalPrice: 450,
    bookedAt: DateTime.now(),
    otp: otp,
  );
}

Map<String, dynamic> _firestoreRideDoc({
  required String rideId,
  required int availableSeats,
  int totalSeats = 3,
  String updateTime = '2026-01-01T10:00:00Z',
}) {
  return {
    'name':
        'projects/${FirebaseConfig.projectId}/databases/(default)/documents/rides/$rideId',
    'updateTime': updateTime,
    'fields': {
      'driverId': {'stringValue': 'drv-1'},
      'driverName': {'stringValue': 'Test Driver'},
      'driverRating': {'doubleValue': 4.9},
      'driverTripsCount': {'integerValue': '24'},
      'originCity': {'stringValue': 'Mumbai'},
      'destinationCity': {'stringValue': 'Pune'},
      'pickupPoint': {'stringValue': 'Dadar TT'},
      'dropPoint': {'stringValue': 'Wakad'},
      'departureTime': {
        'timestampValue':
            DateTime.now().add(const Duration(hours: 4)).toUtc().toIso8601String(),
      },
      'pricePerSeat': {'doubleValue': 450.0},
      'totalSeats': {'integerValue': '$totalSeats'},
      'availableSeats': {'integerValue': '$availableSeats'},
      'vehicleModel': {'stringValue': 'Tata Nexon EV'},
      'vehiclePlate': {'stringValue': 'MH12EV1234'},
      'status': {'stringValue': 'scheduled'},
      'createdAt': {
        'timestampValue': DateTime.now().toUtc().toIso8601String(),
      },
    },
  };
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    OfflineOutboxQueue().clear();
  });

  tearDown(() {
    OfflineOutboxQueue().clear();
  });

  group('1. OutboxSyncCoordinator & OfflineOutboxQueue replay wiring', () {
    test('enqueues transient 5xx failures and replays FIFO when backend recovers',
        () async {
      bool serverOnline = false;
      final replayedPaths = <String>[];

      final client = MockClient((request) async {
        if (!serverOnline) {
          return http.Response('Service Unavailable', 503);
        }
        replayedPaths.add('${request.method} ${request.url.path}');
        return http.Response('{"name": "ok"}', 200);
      });

      final rideService = RideService(httpClient: client);
      final bookingService = BookingService(httpClient: client);
      final coordinator = OutboxSyncCoordinator(
        rideService: rideService,
        bookingService: bookingService,
      );

      final ride = MockData.initialRides.first.copyWith(rideId: 'ride-outbox-1');
      final booking = _sampleBooking(id: 'bkg-outbox-1', rideId: 'ride-outbox-1');

      await rideService.postRide(ride);
      await bookingService.createBooking(booking);

      expect(OfflineOutboxQueue().pendingMutations.length, 2);
      expect(
        OfflineOutboxQueue().pendingMutations.map((m) => m.type).toList(),
        ['post_ride', 'create_booking'],
      );

      serverOnline = true;
      final processedCount = await coordinator.replayPendingMutations();

      expect(processedCount, 2);
      expect(OfflineOutboxQueue().pendingMutations, isEmpty);
      expect(replayedPaths.length, 2);
      expect(replayedPaths.first, contains('/rides/ride-outbox-1'));
      expect(replayedPaths.last, contains('/createBookingAtomic'));

      coordinator.dispose();
    });
  });

  group('2. TokenBucketRateLimiter enforcement', () {
    test('RideService.searchRides enforces burst capacity and throws RateLimitExceededException',
        () async {
      final rideService = RideService(enableRemoteRest: false);

      // Capacity is 15 tokens; first 15 searches succeed.
      for (int i = 0; i < 15; i++) {
        final results = await rideService.searchRides(
          origin: 'Mumbai',
          destination: 'Pune',
        );
        expect(results, isA<List>());
      }

      // 16th immediate search is actively rejected.
      expect(
        () => rideService.searchRides(origin: 'Mumbai', destination: 'Pune'),
        throwsA(isA<RateLimitExceededException>()),
      );
    });

    test('RideProvider.searchRides surfaces RateLimitExceededException via errorMessage',
        () async {
      final rideService = RideService(enableRemoteRest: false);
      final provider = RideProvider(rideService);

      for (int i = 0; i < 15; i++) {
        await provider.searchRides(origin: 'Mumbai', destination: 'Pune');
        expect(provider.errorMessage, isNull);
      }

      await provider.searchRides(origin: 'Mumbai', destination: 'Pune');
      expect(provider.errorMessage, isNotNull);
      expect(provider.errorMessage, contains('Too many ride searches'));
    });
  });

  group('3. Atomic seat booking & concurrency guards', () {
    test('Concurrent bookSeats calls on the last seat allow only one winner',
        () async {
      int serverSeats = 1;
      int version = 1;

      final client = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/rides/ride-race-1')) {
          return http.Response(
            jsonEncode(_firestoreRideDoc(
              rideId: 'ride-race-1',
              availableSeats: serverSeats,
              updateTime: '2026-01-01T10:00:0${version}Z',
            )),
            200,
          );
        }
        if (request.method == 'POST' && request.url.path.endsWith(':commit')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final writes = body['writes'] as List<dynamic>;
          final write = writes.first as Map<String, dynamic>;
          final fields =
              (write['update'] as Map<String, dynamic>)['fields'] as Map<String, dynamic>;
          final nextSeats = int.parse(
            (fields['availableSeats'] as Map<String, dynamic>)['integerValue'] as String,
          );
          if (serverSeats <= 0) {
            return http.Response('{"error": {"status": "ABORTED"}}', 409);
          }
          serverSeats = nextSeats;
          version++;
          return http.Response('{"writeResults": [{}]}', 200);
        }
        return http.Response('Not Found', 404);
      });

      final rideService = RideService(httpClient: client);
      final outcomes = await Future.wait([
        rideService.bookSeats('ride-race-1', 1),
        rideService.bookSeats('ride-race-1', 1),
      ]);

      expect(outcomes.where((ok) => ok).length, 1);
      expect(outcomes.where((ok) => !ok).length, 1);
      expect(serverSeats, 0);
    });

    test('REST 409 precondition conflict rejects stale seat update cleanly',
        () async {
      final client = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode(_firestoreRideDoc(rideId: 'ride-409', availableSeats: 2)),
            200,
          );
        }
        if (request.method == 'POST' && request.url.path.endsWith(':commit')) {
          return http.Response(
            '{"error": {"code": 409, "status": "ABORTED"}}',
            409,
          );
        }
        return http.Response('Not Found', 404);
      });

      final rideService = RideService(httpClient: client);
      final booked = await rideService.bookSeats('ride-409', 1);
      expect(booked, isFalse);
    });
  });

  group('4. Strict 4xx HTTP error semantics', () {
    test('403/400 Firestore REST responses throw FirestoreHttpException and do NOT queue or save',
        () async {
      final client = MockClient((request) async {
        return http.Response(
          '{"error": {"code": 403, "message": "Missing or insufficient permissions."}}',
          403,
        );
      });

      final rideService = RideService(httpClient: client);
      final bookingService = BookingService(httpClient: client);

      final booking = _sampleBooking(id: 'bkg-403');
      await expectLater(
        () => bookingService.createBooking(booking),
        throwsA(
          isA<FirestoreHttpException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.isClientError, 'isClientError', isTrue)
              .having((e) => e.isUnauthorized, 'isUnauthorized', isTrue),
        ),
      );
      expect(OfflineOutboxQueue().pendingMutations, isEmpty);

      final ride = MockData.initialRides.first.copyWith(rideId: 'ride-403');
      await expectLater(
        () => rideService.postRide(ride),
        throwsA(
          isA<FirestoreHttpException>()
              .having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
      expect(OfflineOutboxQueue().pendingMutations, isEmpty);
    });
  });

  group('5. Hashed OTP, driver redaction, & brute-force lockout', () {
    test('OtpCrypto matches RFC/NIST SHA-256 test vector', () {
      expect(
        OtpCrypto.sha256Hex('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('Shared bookings omit OTP & otpHash; driver view is redacted; server Cloud Function verifies & locks',
        () async {
      final booking = _sampleBooking(
        id: 'bkg-otp-hash',
        driverId: 'drv-sec',
        otp: '8426',
      );
      final serializedForRemote = booking.toMap(
        includePlainOtp: false,
        includeOtpHash: false,
      );
      expect(serializedForRemote.containsKey('otp'), isFalse);
      expect(serializedForRemote.containsKey('boardingOtp'), isFalse);
      expect(serializedForRemote.containsKey('otpHash'), isFalse);

      // Local driver redaction removes both plaintext OTP and hash so drivers cannot attack offline.
      final redactedDriverView = booking.redactedForDriver();
      expect(redactedDriverView.otp, '****');
      expect(redactedDriverView.otpHash, isEmpty);
      expect(redactedDriverView.verifyOtp('8426'), isFalse);

      // Offline local verification guard still verifies local cached bookings & locks on 3 wrong guesses.
      final offlineService = BookingService(enableRemoteRest: false);
      expect(booking.verifyOtp('8426'), isTrue);
      expect(booking.verifyOtp('0000'), isFalse);
      expect(offlineService.verifyBookingOtp(booking, '1111'), isFalse);
      expect(offlineService.verifyBookingOtp(booking, '2222'), isFalse);
      expect(offlineService.verifyBookingOtp(booking, '3333'), isFalse);
      expect(offlineService.otpGuard.isLocked(booking.bookingId), isTrue);
      expect(
        () => offlineService.verifyBookingOtp(booking, '8426'),
        throwsA(isA<OtpLockedException>()),
      );

      // Simulate server Cloud Functions creating booking atomically, verifying OTP, & re-issuing PIN.
      final functionCalls = <String, Map<String, dynamic>>{};
      int serverAttempts = 0;

      final client = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path.endsWith('/createBookingAtomic')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final data = body['data'] as Map<String, dynamic>;
          functionCalls['createBookingAtomic'] = data;
          return http.Response(
            jsonEncode({
              'result': {
                'bookingId': data['bookingId'] ?? booking.bookingId,
                'otp': '9154',
                'totalPrice': 450.0,
                'seatsRemaining': 2,
                'status': 'confirmed',
              }
            }),
            200,
          );
        }

        if (request.method == 'POST' && request.url.path.endsWith(':runQuery')) {
          final reqJson = jsonDecode(request.body) as Map<String, dynamic>;
          final fieldPath =
              (((reqJson['structuredQuery'] as Map)['where'] as Map)['fieldFilter']
                  as Map)['field']['fieldPath'];
          expect(fieldPath, 'driverId');

          return http.Response(
            jsonEncode([
              {
                'document': {
                  'name':
                      'projects/${FirebaseConfig.projectId}/databases/(default)/documents/bookings/bkg-otp-hash',
                  'fields': {
                    'rideId': {'stringValue': booking.rideId},
                    'driverId': {'stringValue': booking.driverId},
                    'passengerId': {'stringValue': booking.passengerId},
                    'passengerName': {'stringValue': booking.passengerName},
                    'passengerPhone': {'stringValue': booking.passengerPhone},
                    'driverName': {'stringValue': booking.driverName},
                    'originCity': {'stringValue': booking.originCity},
                    'destinationCity': {'stringValue': booking.destinationCity},
                    'departureTime': {
                      'timestampValue':
                          booking.departureTime.toUtc().toIso8601String(),
                    },
                    'seatsBooked': {'integerValue': '1'},
                    'totalPrice': {'doubleValue': 450.0},
                    'status': {'stringValue': 'confirmed'},
                    'bookedAt': {
                      'timestampValue': booking.bookedAt.toUtc().toIso8601String(),
                    },
                  },
                }
              }
            ]),
            200,
          );
        }

        if (request.method == 'POST' &&
            request.url.path.endsWith('/verifyBoardingOtp')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final data = body['data'] as Map<String, dynamic>;
          final submittedOtp = data['otp'] as String;
          if (serverAttempts >= 3) {
            return http.Response(
              jsonEncode({'error': {'status': 'RESOURCE_EXHAUSTED'}}),
              429,
            );
          }
          if (submittedOtp == '9154' || submittedOtp == '6280') {
            return http.Response(
              jsonEncode({'result': {'verified': true, 'status': 'in_progress'}}),
              200,
            );
          }
          serverAttempts++;
          return http.Response(
            jsonEncode({
              'result': {
                'verified': false,
                'attemptsRemaining': 3 - serverAttempts,
                'locked': serverAttempts >= 3,
              }
            }),
            200,
          );
        }

        if (request.method == 'POST' &&
            request.url.path.endsWith('/reissueBoardingOtp')) {
          serverAttempts = 0;
          return http.Response(
            jsonEncode({
              'result': {
                'bookingId': booking.bookingId,
                'otp': '6280',
              }
            }),
            200,
          );
        }

        return http.Response('Not Found', 404);
      });

      final bookingService = BookingService(httpClient: client);
      final serverCreated = await bookingService.createBooking(booking);
      expect(functionCalls.containsKey('createBookingAtomic'), isTrue);
      expect(serverCreated.otp, '9154');

      final driverBookings = await bookingService.getBookingsForDriver('drv-sec');
      expect(driverBookings.length, 1);
      expect(driverBookings.first.otp, '****');
      expect(driverBookings.first.otpHash, isEmpty);

      expect(
        await bookingService.verifyBookingOtpRemote(driverBookings.first, '1111'),
        isFalse,
      );
      expect(
        await bookingService.verifyBookingOtpRemote(driverBookings.first, '2222'),
        isFalse,
      );
      await expectLater(
        () => bookingService.verifyBookingOtpRemote(driverBookings.first, '3333'),
        throwsA(isA<OtpLockedException>()),
      );

      // Passenger re-issues PIN -> resets lockout & verifies with new PIN.
      final reissuedOtp = await bookingService.reissueBoardingOtp(
        booking.bookingId,
        booking.passengerId,
      );
      expect(reissuedOtp, '6280');
      expect(
        await bookingService.verifyBookingOtpRemote(driverBookings.first, '6280'),
        isTrue,
      );
    });

    test('BookingService.cancelBooking invokes cancelBookingAtomic Cloud Function cleanly',
        () async {
      bool calledCancelAtomic = false;
      final booking = _sampleBooking(id: 'bkg-cancel-1', rideId: 'ride-100');

      final client = MockClient((request) async {
        if (request.url.path.endsWith('/createBookingAtomic')) {
          return http.Response(
            jsonEncode({
              'result': {
                'bookingId': booking.bookingId,
                'otp': '5123',
                'totalPrice': 450.0,
                'status': 'confirmed',
              }
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/cancelBookingAtomic')) {
          calledCancelAtomic = true;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect((body['data'] as Map)['bookingId'], booking.bookingId);
          return http.Response(
            jsonEncode({
              'result': {
                'bookingId': booking.bookingId,
                'status': 'cancelled',
                'seatsRestored': 1,
                'availableSeats': 3,
              }
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final bookingService = BookingService(httpClient: client);
      await bookingService.createBooking(booking);
      final cancelled = await bookingService.cancelBooking(booking.bookingId);

      expect(calledCancelAtomic, isTrue);
      expect(cancelled, isTrue);
      final stored = await bookingService.getUserBookings(booking.passengerId);
      expect(stored.first.status, 'cancelled');
    });

    test('BookingModel default constructor & generateFallbackOtp generate CSPRNG PINs without 4829 fallback',
        () {
      final generated = <String>{
        for (int i = 0; i < 12; i++) BookingModel.generateFallbackOtp('same-id'),
      };
      expect(generated.length, greaterThan(1));
      for (final code in generated) {
        expect(RegExp(r'^\d{4}$').hasMatch(code), isTrue);
      }
    });
  });

  group('6. Non-web SharedPreferences disk persistence', () {
    test('OfflineOutboxQueue persists enqueued mutations to SharedPreferences',
        () async {
      await OfflineOutboxQueue().enqueue(
        type: 'create_booking',
        payload: {'bookingId': 'disk-persist-1'},
      );
      // Allow unawaited SharedPreferences persist microtask to flush.
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString('cs_outbox_mutations');
      expect(stored, isNotNull);
      expect(stored, contains('disk-persist-1'));
    });
  });

  group('7. AuthService demo-flag & session-restore hardening', () {
    test('AuthService disables demo fallback accounts and local session spoofing by default',
        () async {
      SharedPreferences.setMockInitialValues({
        'is_logged_in': true,
        'user_uid': 'spoofed-uid',
        'user_name': 'Saved User',
        'user_email': 'spoof@vjti.ac.in',
      });

      final strictAuth = AuthService();
      await strictAuth.initSession();
      expect(strictAuth.isLoggedIn, isFalse);

      final demoRejected = await strictAuth.signInWithEmail(
        'rahul.passenger@vjti.ac.in',
        'password123',
      );
      expect(demoRejected, isNull);
      expect(() => strictAuth.quickLoginCustomer(), throwsStateError);

      final explicitDemoAuth = AuthService(allowDemoAuth: true);
      final demoUser = await explicitDemoAuth.signInWithEmail(
        'rahul.passenger@vjti.ac.in',
        'password123',
      );
      expect(demoUser, isNotNull);
      expect(explicitDemoAuth.isLoggedIn, isTrue);
    });
  });
}
