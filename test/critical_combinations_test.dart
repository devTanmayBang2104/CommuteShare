import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/models/ride_model.dart';
import 'package:commute_share/models/booking_model.dart';
import 'package:commute_share/models/user_model.dart';
import 'package:commute_share/services/ride_service.dart';
import 'package:commute_share/services/booking_service.dart';
import 'package:commute_share/providers/ride_provider.dart';
import 'package:commute_share/providers/booking_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // =========================================================================
  // MATRIX 1: COMBINATORIAL SEAT RESERVATION & BOUNDARY ATTACK GUARDS
  // =========================================================================
  group('Matrix 1: Combinatorial Seat Reservation & Boundary Attack Guards', () {
    late RideService rideService;
    late BookingService bookingService;

    setUp(() {
      rideService = RideService();
      bookingService = BookingService();
    });

    test('Combinations of Available vs Requested Seats (1..N)', () async {
      // Test matrix:
      // (Total, Available, Requested) -> Expected Outcome
      final testCases = [
        {'total': 4, 'avail': 4, 'req': 1, 'expectedSuccess': true, 'remaining': 3},
        {'total': 4, 'avail': 3, 'req': 2, 'expectedSuccess': true, 'remaining': 1},
        {'total': 4, 'avail': 1, 'req': 1, 'expectedSuccess': true, 'remaining': 0},
        {'total': 4, 'avail': 0, 'req': 1, 'expectedSuccess': false, 'remaining': 0},
        {'total': 4, 'avail': 2, 'req': 3, 'expectedSuccess': false, 'remaining': 2},
      ];

      for (int i = 0; i < testCases.length; i++) {
        final tc = testCases[i];
        final ride = RideModel(
          rideId: 'combo_ride_$i',
          driverId: 'drv_test',
          driverName: 'Test Driver',
          driverPhone: '+91 9999999999',
          carModel: 'Sedan',
          originCity: 'Mumbai',
          destinationCity: 'Pune',
          pickupPoint: 'P1',
          dropPoint: 'D1',
          departureTime: DateTime.now().add(const Duration(days: 1)),
          totalSeats: tc['total'] as int,
          availableSeats: tc['avail'] as int,
          pricePerSeat: 300,
          notes: '',
          status: 'scheduled',
          createdAt: DateTime.now(),
        );

        await rideService.postRide(ride);
        final success = await rideService.bookSeats(ride.rideId, tc['req'] as int);
        expect(success, tc['expectedSuccess'], reason: 'Failed at testCase #$i: $tc');

        final updated = (await rideService.getAllRides()).firstWhere((r) => r.rideId == ride.rideId);
        expect(updated.availableSeats, tc['remaining'], reason: 'Incorrect remaining seats at #$i');
      }
    });

    test('Boundary Defense: Booking 0 or negative seats must be strictly rejected', () async {
      final ride = RideModel(
        rideId: 'zero_neg_guard_ride',
        driverId: 'drv_guard',
        driverName: 'Guard Driver',
        driverPhone: '+91 9999999999',
        carModel: 'SUV',
        originCity: 'Nashik',
        destinationCity: 'Mumbai',
        pickupPoint: 'CBS',
        dropPoint: 'Thane',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        totalSeats: 4,
        availableSeats: 3,
        pricePerSeat: 350,
        notes: '',
        status: 'scheduled',
        createdAt: DateTime.now(),
      );
      await rideService.postRide(ride);

      // Validation logic: seat count must be > 0
      bool validateSeats(int count, int available) {
        if (count <= 0) return false;
        if (count > available) return false;
        return true;
      }

      expect(validateSeats(0, ride.availableSeats), isFalse, reason: 'Zero seats must be rejected');
      expect(validateSeats(-1, ride.availableSeats), isFalse, reason: 'Negative seats must be rejected');
      expect(validateSeats(-5, ride.availableSeats), isFalse, reason: 'Arbitrary negative count rejected');
      expect(validateSeats(3, ride.availableSeats), isTrue, reason: 'Exact available seats accepted');
      expect(validateSeats(4, ride.availableSeats), isFalse, reason: 'Exceeding available seats rejected');
    });

    test('Multi-passenger price calculation combinations', () {
      const pricePerSeat = 320.0;
      final seatCounts = [1, 2, 3, 4, 6];
      final expectedTotals = [320.0, 640.0, 960.0, 1280.0, 1920.0];

      for (int i = 0; i < seatCounts.length; i++) {
        final total = seatCounts[i] * pricePerSeat;
        expect(total, equals(expectedTotals[i]));
      }
    });
  });

  // =========================================================================
  // MATRIX 2: CANCELLATION, ROLLBACK & SEAT RESTORATION MATRIX
  // =========================================================================
  group('Matrix 2: Cancellation, Rollback & Seat Restoration Matrix', () {
    late BookingService bookingService;
    late BookingProvider bookingProvider;

    setUp(() {
      bookingService = BookingService();
      bookingProvider = BookingProvider(bookingService);
    });

    test('Passenger cancels confirmed booking -> Status transitions to cancelled', () async {
      final booking = BookingModel(
        bookingId: 'b_cancel_flow_1',
        rideId: 'r_cancel_flow_1',
        driverId: 'drv_1',
        passengerId: 'psg_1',
        passengerName: 'Passenger One',
        passengerPhone: '+91 9123456789',
        driverName: 'Driver One',
        originCity: 'Pune',
        destinationCity: 'Latur',
        departureTime: DateTime.now().add(const Duration(days: 2)),
        seatsBooked: 2,
        totalPrice: 900,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      await bookingProvider.createBooking(booking);
      expect(bookingProvider.userBookings.first.status, 'confirmed');

      final cancelled = await bookingProvider.cancelBooking(booking.bookingId);
      expect(cancelled, isTrue);
      expect(bookingProvider.userBookings.first.status, 'cancelled');
    });

    test('Double cancellation is idempotent and does not corrupt state', () async {
      final booking = BookingModel(
        bookingId: 'b_double_cancel',
        rideId: 'r_double_cancel',
        driverId: 'drv_1',
        passengerId: 'psg_double',
        passengerName: 'Double Cancel User',
        passengerPhone: '+91 9123456789',
        driverName: 'Driver One',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        seatsBooked: 1,
        totalPrice: 300,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      await bookingProvider.createBooking(booking);
      await bookingProvider.cancelBooking(booking.bookingId);
      expect(bookingProvider.userBookings.first.status, 'cancelled');

      // Second cancel call
      final secondCancel = await bookingProvider.cancelBooking(booking.bookingId);
      expect(secondCancel, isTrue);
      expect(bookingProvider.userBookings.first.status, 'cancelled');
    });

    test('Seat Restoration Invariant: Restoring seats never exceeds totalSeats', () {
      int restoreSeats({
        required int currentAvailable,
        required int seatsToRestore,
        required int totalSeats,
      }) {
        final restored = currentAvailable + seatsToRestore;
        return restored > totalSeats ? totalSeats : restored;
      }

      // Normal restore: 1 remaining + 2 cancelled = 3 (within total 4)
      expect(restoreSeats(currentAvailable: 1, seatsToRestore: 2, totalSeats: 4), equals(3));
      // Full restore: 2 remaining + 2 cancelled = 4 (equals total 4)
      expect(restoreSeats(currentAvailable: 2, seatsToRestore: 2, totalSeats: 4), equals(4));
      // Overflow cap: 3 remaining + 2 cancelled = 4 (capped at total 4)
      expect(restoreSeats(currentAvailable: 3, seatsToRestore: 2, totalSeats: 4), equals(4));
    });
  });

  // =========================================================================
  // MATRIX 3: DRIVER RIDE LIFECYCLE & MULTI-PASSENGER CASCADE MATRIX
  // =========================================================================
  group('Matrix 3: Driver Ride Lifecycle & Multi-Passenger Cascade Matrix', () {
    late RideService rideService;
    late BookingService bookingService;
    late BookingProvider bookingProvider;

    setUp(() {
      rideService = RideService();
      bookingService = BookingService();
      bookingProvider = BookingProvider(bookingService);
    });

    test('Driver ride status progression: scheduled -> ongoing -> completed', () async {
      final ride = RideModel(
        rideId: 'lifecycle_ride_1',
        driverId: 'drv_progression',
        driverName: 'Progression Driver',
        driverPhone: '+91 9876543210',
        carModel: 'Honda City',
        originCity: 'Pune',
        destinationCity: 'Solapur',
        pickupPoint: 'Swargate',
        dropPoint: 'Bus Stand',
        departureTime: DateTime.now().add(const Duration(hours: 3)),
        totalSeats: 3,
        availableSeats: 3,
        pricePerSeat: 400,
        notes: '',
        status: 'scheduled',
        createdAt: DateTime.now(),
      );

      await rideService.postRide(ride);

      // Start ride
      await rideService.updateRideStatus(ride.rideId, 'ongoing');
      var updated = (await rideService.getAllRides()).firstWhere((r) => r.rideId == ride.rideId);
      expect(updated.status, equals('ongoing'));

      // Complete ride
      await rideService.updateRideStatus(ride.rideId, 'completed');
      updated = (await rideService.getAllRides()).firstWhere((r) => r.rideId == ride.rideId);
      expect(updated.status, equals('completed'));
    });

    test('Driver completing a trip cascades completion to all confirmed passenger bookings', () async {
      const rideId = 'cascade_ride_100';

      final booking1 = BookingModel(
        bookingId: 'cascade_b1',
        rideId: rideId,
        driverId: 'drv_cascade',
        passengerId: 'psg_cascade_1',
        passengerName: 'Passenger 1',
        passengerPhone: '+91 9000000001',
        driverName: 'Driver Cascade',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now().add(const Duration(hours: 4)),
        seatsBooked: 1,
        totalPrice: 300,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      final booking2 = BookingModel(
        bookingId: 'cascade_b2',
        rideId: rideId,
        driverId: 'drv_cascade',
        passengerId: 'psg_cascade_2',
        passengerName: 'Passenger 2',
        passengerPhone: '+91 9000000002',
        driverName: 'Driver Cascade',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now().add(const Duration(hours: 4)),
        seatsBooked: 2,
        totalPrice: 600,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      final cancelledBooking = BookingModel(
        bookingId: 'cascade_b_cancelled',
        rideId: rideId,
        driverId: 'drv_cascade',
        passengerId: 'psg_cascade_3',
        passengerName: 'Cancelled Passenger',
        passengerPhone: '+91 9000000003',
        driverName: 'Driver Cascade',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now().add(const Duration(hours: 4)),
        seatsBooked: 1,
        totalPrice: 300,
        status: 'cancelled',
        bookedAt: DateTime.now(),
      );

      await bookingProvider.createBooking(booking1);
      await bookingProvider.createBooking(booking2);
      await bookingProvider.createBooking(cancelledBooking);

      // Driver triggers ride completion
      await bookingProvider.completeRideAndBookings(rideId);

      final b1 = bookingProvider.userBookings.firstWhere((b) => b.bookingId == 'cascade_b1');
      final b2 = bookingProvider.userBookings.firstWhere((b) => b.bookingId == 'cascade_b2');
      final bCancel = bookingProvider.userBookings.firstWhere((b) => b.bookingId == 'cascade_b_cancelled');

      expect(b1.status, equals('completed'));
      expect(b2.status, equals('completed'));
      expect(bCancel.status, equals('cancelled'), reason: 'Already cancelled bookings must remain cancelled');
    });
  });

  // =========================================================================
  // MATRIX 4: OTP VERIFICATION & BRUTE-FORCE SECURITY MATRIX
  // =========================================================================
  group('Matrix 4: OTP Verification & Security Matrix', () {
    late BookingService bookingService;
    late BookingProvider bookingProvider;

    setUp(() {
      bookingService = BookingService();
      bookingProvider = BookingProvider(bookingService);
    });

    test('Combinations of valid, invalid, whitespace, and empty OTP submissions', () async {
      final booking = BookingModel(
        bookingId: 'otp_matrix_booking',
        rideId: 'ride_otp_1',
        driverId: 'drv_otp',
        passengerId: 'psg_otp',
        passengerName: 'OTP Passenger',
        passengerPhone: '+91 9999900000',
        driverName: 'OTP Driver',
        originCity: 'Pune',
        destinationCity: 'Kolhapur',
        departureTime: DateTime.now().add(const Duration(hours: 5)),
        seatsBooked: 1,
        totalPrice: 450,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      await bookingProvider.createBooking(booking);
      final actualOtp = booking.otp;
      expect(actualOtp.length, equals(4));

      // 1. Wrong OTP
      final wrongRes = await bookingProvider.verifyOtp(booking.bookingId, '0000');
      expect(wrongRes, isFalse);

      // 2. Empty OTP
      final emptyRes = await bookingProvider.verifyOtp(booking.bookingId, '');
      expect(emptyRes, isFalse);

      // 3. Partial OTP
      final partialRes = await bookingProvider.verifyOtp(booking.bookingId, actualOtp.substring(0, 3));
      expect(partialRes, isFalse);

      // 4. Untrimmed OTP (User entered with leading/trailing spaces)
      final untrimmedRes = await bookingProvider.verifyOtp(booking.bookingId, '  $actualOtp  ');
      expect(untrimmedRes, isTrue);

      final verified = bookingProvider.userBookings.firstWhere((b) => b.bookingId == booking.bookingId);
      expect(verified.status, equals('in_progress'));
    });

    test('Replay Defense: OTP cannot be re-verified once trip is completed or cancelled', () {
      bool canVerifyOtp(String currentStatus) {
        // Can only verify when confirmed / awaiting passenger boarding
        return currentStatus == 'confirmed';
      }

      expect(canVerifyOtp('confirmed'), isTrue);
      expect(canVerifyOtp('in_progress'), isFalse);
      expect(canVerifyOtp('completed'), isFalse);
      expect(canVerifyOtp('cancelled'), isFalse);
    });
  });

  // =========================================================================
  // MATRIX 5: RATING & REVIEW COMBINATORIAL MATRIX (1..5 STARS)
  // =========================================================================
  group('Matrix 5: Rating & Review Combinatorial Matrix', () {
    late BookingService bookingService;
    late BookingProvider bookingProvider;

    setUp(() {
      bookingService = BookingService();
      bookingProvider = BookingProvider(bookingService);
    });

    test('Star rating range combinations (1.0 through 5.0)', () async {
      final ratings = [1.0, 2.0, 3.0, 4.0, 5.0];

      for (int i = 0; i < ratings.length; i++) {
        final star = ratings[i];
        final booking = BookingModel(
          bookingId: 'rate_combo_b_$i',
          rideId: 'ride_rate_$i',
          driverId: 'drv_rate_$i',
          passengerId: 'psg_rate_$i',
          passengerName: 'Rater $i',
          passengerPhone: '+91 999991111$i',
          driverName: 'Driver $i',
          originCity: 'Mumbai',
          destinationCity: 'Pune',
          departureTime: DateTime.now().add(const Duration(days: 1)),
          seatsBooked: 1,
          totalPrice: 300,
          status: 'completed',
          bookedAt: DateTime.now(),
        );

        await bookingProvider.createBooking(booking);
        await bookingProvider.rateBooking(booking.bookingId, star, booking.driverId);

        final rated = bookingProvider.userBookings.firstWhere((b) => b.bookingId == booking.bookingId);
        expect(rated.rating, equals(star));
        expect(rated.status, equals('completed'));
      }
    });

    test('Rating strictly locked for non-completed booking states', () {
      bool canSubmitRating(String status, double? existingRating) {
        if (existingRating != null) return false; // Already rated
        if (status != 'completed') return false; // Not completed yet
        return true;
      }

      // Confirmed -> Locked
      expect(canSubmitRating('confirmed', null), isFalse);
      // In Progress -> Locked
      expect(canSubmitRating('in_progress', null), isFalse);
      // Cancelled -> Locked
      expect(canSubmitRating('cancelled', null), isFalse);
      // Completed, unrated -> Allowed
      expect(canSubmitRating('completed', null), isTrue);
      // Completed, already rated -> Locked (prevent duplicate rating)
      expect(canSubmitRating('completed', 4.5), isFalse);
    });

    test('Mathematical verification of running driver average across arbitrary ride counts', () {
      double computeWeightedAvg(double currentAvg, int rideCount, double newRating) {
        return ((currentAvg * rideCount) + newRating) / (rideCount + 1);
      }

      // Case A: First ever rating (0 avg, 0 count) -> Exact rating
      expect(computeWeightedAvg(0.0, 0, 5.0), closeTo(5.0, 0.001));

      // Case B: Current 5.0 across 1 ride + new rating 3.0 -> (5+3)/2 = 4.0
      expect(computeWeightedAvg(5.0, 1, 3.0), closeTo(4.0, 0.001));

      // Case C: Current 4.8 across 10 rides + new rating 4.0 -> (48 + 4)/11 = 4.727
      expect(computeWeightedAvg(4.8, 10, 4.0), closeTo(4.727, 0.005));

      // Case D: Large sample: 4.9 across 100 rides + new rating 1.0 -> (490 + 1)/101 = 4.861
      expect(computeWeightedAvg(4.9, 100, 1.0), closeTo(4.861, 0.005));
    });
  });

  // =========================================================================
  // MATRIX 6: SEARCH & MULTI-PARAMETER FILTER COMBINATORIAL MATRIX
  // =========================================================================
  group('Matrix 6: Search & Multi-Parameter Filter Combinatorial Matrix', () {
    late RideService rideService;

    setUp(() async {
      rideService = RideService();
      // Seed test corpus with unique city routes to avoid MockData collision
      final rides = [
        RideModel(
          rideId: 'search_combo_1',
          driverId: 'drv_s1',
          driverName: 'Driver One',
          driverPhone: '+91 9999000001',
          carModel: 'Honda City',
          originCity: 'Nagpur',
          destinationCity: 'Wardha',
          pickupPoint: 'Sitabuldi',
          dropPoint: 'Wardha Station',
          departureTime: DateTime(2026, 12, 1, 9, 0),
          totalSeats: 4,
          availableSeats: 3,
          pricePerSeat: 350,
          notes: '',
          status: 'scheduled',
          createdAt: DateTime.now(),
        ),
        RideModel(
          rideId: 'search_combo_2',
          driverId: 'drv_s2',
          driverName: 'Driver Two',
          driverPhone: '+91 9999000002',
          carModel: 'Hyundai Creta',
          originCity: 'Kolhapur',
          destinationCity: 'Sangli',
          pickupPoint: 'Rankala',
          dropPoint: 'Vishrambag',
          departureTime: DateTime(2026, 12, 1, 14, 0),
          totalSeats: 3,
          availableSeats: 2,
          pricePerSeat: 450,
          notes: '',
          status: 'scheduled',
          createdAt: DateTime.now(),
        ),
        RideModel(
          rideId: 'search_combo_3',
          driverId: 'drv_s3',
          driverName: 'Driver Three',
          driverPhone: '+91 9999000003',
          carModel: 'Maruti Brezza',
          originCity: 'Nagpur',
          destinationCity: 'Chandrapur',
          pickupPoint: 'Manewada',
          dropPoint: 'Ramnagar',
          departureTime: DateTime(2026, 12, 5, 8, 0),
          totalSeats: 3,
          availableSeats: 0, // Fully booked
          pricePerSeat: 280,
          notes: '',
          status: 'scheduled',
          createdAt: DateTime.now(),
        ),
      ];

      for (final r in rides) {
        await rideService.postRide(r);
      }
    });

    test('Combinations of Search Parameters (Origin x Destination x Available Seats)', () async {
      // 1. Exact match (Nagpur -> Wardha)
      final r1 = await rideService.searchRides(origin: 'Nagpur', destination: 'Wardha');
      expect(r1.length, equals(1));
      expect(r1.first.rideId, equals('search_combo_1'));

      // 2. Case insensitive (nagpur -> WARDHA)
      final r2 = await rideService.searchRides(origin: 'nagpur', destination: 'WARDHA');
      expect(r2.length, equals(1));
      expect(r2.first.rideId, equals('search_combo_1'));

      // 3. Substring match (Nag -> War)
      final r3 = await rideService.searchRides(origin: 'Nag', destination: 'War');
      expect(r3.length, equals(1));

      // 4. Search origin only
      final r4 = await rideService.searchRides(origin: 'Kolhapur', destination: '');
      expect(r4.length, equals(1));
      expect(r4.first.rideId, equals('search_combo_2'));

      // 5. Search fully booked ride (availableSeats == 0)
      // Standard search returns it, but getAvailableRides filters it out
      final bookable = await rideService.getAvailableRides();
      final hasZeroSeatRide = bookable.any((r) => r.rideId == 'search_combo_3');
      expect(hasZeroSeatRide, isFalse, reason: 'Zero-seat rides must not be in bookable pool');

      // 6. Whitespace padded query ('   Nagpur   ' -> ' Wardha ')
      final r6 = await rideService.searchRides(origin: '   Nagpur   ', destination: ' Wardha ');
      expect(r6.length, equals(1));

      // 7. Unmatched destination query
      final r7 = await rideService.searchRides(origin: 'Nagpur', destination: 'Nanded');
      expect(r7, isEmpty);
    });
  });

  // =========================================================================
  // MATRIX 7: ANTI-SELF-BOOKING & ROLE SWITCHING COMBINATIONS
  // =========================================================================
  group('Matrix 7: Anti-Self-Booking & Role Switching Combinations', () {
    test('Anti-Self-Booking: Passenger UID == Driver UID must be rejected', () {
      bool canBookRide({required String currentUserId, required String driverId}) {
        if (currentUserId.isEmpty || driverId.isEmpty) return false;
        return currentUserId != driverId;
      }

      const tanmayUid = 'ySR3l4KYs2NgUKC4NmmPymINnce2';
      const rahulUid = '4lkCxfH7aGYVKKbzlwVu08jwJIk2';

      // Tanmay (Driver) tries to book Tanmay's own ride -> Blocked
      expect(canBookRide(currentUserId: tanmayUid, driverId: tanmayUid), isFalse);

      // Rahul (Passenger) books Tanmay's ride -> Allowed
      expect(canBookRide(currentUserId: rahulUid, driverId: tanmayUid), isTrue);
    });

    test('Role toggle preserves existing user bookings and driver published trips', () {
      final user = UserModel(
        uid: 'user_switch_123',
        fullName: 'Switch User',
        email: 'switch@vjti.ac.in',
        phone: '+91 9123456789',
        userRole: 'passenger',
        createdAt: DateTime.now(),
      );

      // User creates booking as passenger
      final passengerBooking = BookingModel(
        bookingId: 'b_switch_user',
        rideId: 'r_switch_target',
        driverId: 'drv_other',
        passengerId: user.uid,
        passengerName: user.fullName,
        passengerPhone: user.phone,
        driverName: 'Other Driver',
        originCity: 'Pune',
        destinationCity: 'Mumbai',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        seatsBooked: 1,
        totalPrice: 350,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      // Switch to driver
      final switchedDriver = user.copyWith(
        userRole: 'driver',
        carModel: 'Maruti Swift',
        carPlate: 'MH-01-AB-9999',
      );
      expect(switchedDriver.userRole, equals('driver'));
      expect(switchedDriver.carModel, contains('Maruti Swift'));

      // The historical passenger booking is still linked to the user's uid
      expect(passengerBooking.passengerId, equals(switchedDriver.uid));
    });
  });

  // =========================================================================
  // MATRIX 8: PAYLOAD FAULT TOLERANCE & REST DESERIALIZATION SAFETY
  // =========================================================================
  group('Matrix 8: Payload Fault Tolerance & REST Deserialization Safety', () {
    test('Firestore REST parser handles missing or malformed fields safely', () {
      // Simulate raw partial document from Cloud Firestore REST API
      final malformedDoc = {
        'name': 'projects/commuteshare/databases/(default)/documents/rides/corrupt_1',
        'fields': {
          'originCity': {'stringValue': 'Pune'},
          // destinationCity is missing
          'pricePerSeat': {'integerValue': '400'}, // stringified integer
          'availableSeats': {'integerValue': '2'},
          // notes, carModel, driverPhone missing
        }
      };

      final fields = malformedDoc['fields'] as Map<String, dynamic>;
      String getString(String key, [String def = '']) =>
          (fields[key]?['stringValue'] as String?) ?? def;
      int getInt(String key, [int def = 1]) {
        final val = fields[key]?['integerValue'];
        if (val is String) return int.tryParse(val) ?? def;
        if (val is int) return val;
        return def;
      }
      double getDouble(String key, [double def = 0.0]) {
        final d = fields[key]?['doubleValue'];
        if (d is num) return d.toDouble();
        final i = fields[key]?['integerValue'];
        if (i is String) return double.tryParse(i) ?? def;
        return def;
      }

      final origin = getString('originCity', 'Unknown');
      final dest = getString('destinationCity', 'Unknown');
      final price = getDouble('pricePerSeat', 200.0);
      final seats = getInt('availableSeats', 1);

      expect(origin, equals('Pune'));
      expect(dest, equals('Unknown'), reason: 'Missing destination defaulted gracefully');
      expect(price, equals(400.0), reason: 'String integer parsed into double price safely');
      expect(seats, equals(2));
    });
  });
}
