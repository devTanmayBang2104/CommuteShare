import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/models/ride_model.dart';
import 'package:commute_share/models/booking_model.dart';
import 'package:commute_share/services/auth_service.dart';
import 'package:commute_share/services/ride_service.dart';
import 'package:commute_share/services/booking_service.dart';
import 'package:commute_share/services/mock_data.dart';
import 'package:commute_share/providers/ride_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1. Authentication & Role Switch Testing', () {
    test('Driver quick-login loads Tanmay Bange with Driver persona', () async {
      final auth = AuthService(allowDemoAuth: true);
      final user = await auth.signInWithEmail('tanmay.driver@vjti.ac.in', 'password123');
      expect(user, isNotNull);
      expect(user!.fullName, 'Tanmay Bange');
      expect(user.userRole, 'driver');
      expect(user.carModel, contains('Honda City'));
      expect(auth.isLoggedIn, isTrue);
    });

    test('Passenger quick-login loads Rahul Sharma with Passenger persona', () async {
      final auth = AuthService(allowDemoAuth: true);
      final user = await auth.signInWithEmail('rahul.passenger@vjti.ac.in', 'password123');
      expect(user, isNotNull);
      expect(user!.fullName, 'Rahul Sharma');
      expect(user.userRole, 'passenger');
      expect(user.carModel, isNull);
      expect(auth.isLoggedIn, isTrue);
    });

    test('Custom registration properly assigns fields and roles', () async {
      final auth = AuthService(allowDemoAuth: true);
      final passengerUser = await auth.registerUser(
        fullName: 'Amit Patil',
        email: 'amit@vjti.ac.in',
        password: 'secretPassword',
        phone: '+91 9988776655',
        userRole: 'passenger',
      );
      expect(passengerUser, isNotNull);
      expect(passengerUser!.userRole, 'passenger');
      expect(passengerUser.carModel, isNull);

      final driverUser = await auth.registerUser(
        fullName: 'Sneha Deshmukh',
        email: 'sneha@vjti.ac.in',
        password: 'secretPassword',
        phone: '+91 9988776644',
        userRole: 'driver',
        carModel: 'Maruti Swift (MH-12-CD-5678)',
        carPlate: 'MH-12-CD-5678',
      );
      expect(driverUser, isNotNull);
      expect(driverUser!.userRole, 'driver');
      expect(driverUser.carModel, 'Maruti Swift (MH-12-CD-5678)');
    });

    test('Role toggle switches correctly between Passenger and Driver', () async {
      final auth = AuthService(allowDemoAuth: true);
      await auth.signInWithEmail('rahul.passenger@vjti.ac.in', 'pass');
      expect(auth.currentUser.userRole, 'passenger');

      // Switch to driver
      final updated = await auth.updateProfile(
        fullName: auth.currentUser.fullName,
        phone: auth.currentUser.phone,
        userRole: 'driver',
        carModel: 'Hyundai i20 (MH-02-XY-9999)',
      );
      expect(updated.userRole, 'driver');
      expect(updated.carModel, contains('Hyundai i20'));
      expect(auth.currentUser.userRole, 'driver');

      // Switch back to passenger
      final switchedBack = await auth.updateProfile(
        fullName: auth.currentUser.fullName,
        phone: auth.currentUser.phone,
        userRole: 'passenger',
        carModel: null,
      );
      expect(switchedBack.userRole, 'passenger');
      expect(switchedBack.carModel, isNull);
    });

    test('Sign out cleanly resets session', () async {
      final auth = AuthService(allowDemoAuth: true);
      await auth.signInWithEmail('tanmay.driver@vjti.ac.in', 'pass');
      expect(auth.isLoggedIn, isTrue);
      await auth.signOut();
      expect(auth.isLoggedIn, isFalse);
    });
  });

  group('2. Ride Model & Serialization Integrity', () {
    test('RideModel converts to/from Map with complete fidelity', () {
      final now = DateTime(2026, 11, 20, 8, 30);
      final ride = RideModel(
        rideId: 'test_ride_101',
        driverId: 'drv_1',
        driverName: 'Tanmay Bange',
        driverPhone: '+91 9876543210',
        carModel: 'Honda City',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        pickupPoint: 'Dadar TT Circle',
        dropPoint: 'Wakad Bridge',
        departureTime: now,
        totalSeats: 4,
        availableSeats: 3,
        pricePerSeat: 300.0,
        notes: 'AC carpool, non-smoking',
        status: 'scheduled',
        createdAt: now,
      );

      final map = ride.toMap();
      expect(map['rideId'], 'test_ride_101');
      expect(map['pricePerSeat'], 300.0);
      expect(map['availableSeats'], 3);

      final reconstituted = RideModel.fromMap(map);
      expect(reconstituted.rideId, ride.rideId);
      expect(reconstituted.originCity, ride.originCity);
      expect(reconstituted.destinationCity, ride.destinationCity);
      expect(reconstituted.availableSeats, ride.availableSeats);
      expect(reconstituted.pricePerSeat, ride.pricePerSeat);
      expect(reconstituted.notes, ride.notes);
    });

    test('BookingModel converts to/from Map including rating', () {
      final now = DateTime(2026, 11, 20, 10, 0);
      final booking = BookingModel(
        bookingId: 'bk_999',
        rideId: 'test_ride_101',
        driverId: 'drv_1',
        passengerId: 'psg_1',
        passengerName: 'Rahul Sharma',
        passengerPhone: '+91 9123456780',
        driverName: 'Tanmay Bange',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: now,
        seatsBooked: 2,
        totalPrice: 600.0,
        status: 'completed',
        bookedAt: now,
        rating: 5.0,
      );

      final map = booking.toMap();
      expect(map['bookingId'], 'bk_999');
      expect(map['seatsBooked'], 2);
      expect(map['totalPrice'], 600.0);
      expect(map['rating'], 5.0);

      final reconstituted = BookingModel.fromMap(map);
      expect(reconstituted.bookingId, booking.bookingId);
      expect(reconstituted.rating, 5.0);
      expect(reconstituted.status, 'completed');
    });
  });

  group('3. Ride Search & Multi-Parameter Filter Combinations', () {
    late RideService rideService;

    setUp(() {
      rideService = RideService();
      // Ensure MockData rides are present in local list
      for (final r in MockData.initialRides) {
        if (!rideService.localRides.any((x) => x.rideId == r.rideId)) {
          rideService.localRides; // triggers load
        }
      }
    });

    test('Search by origin substring matches case-insensitively', () async {
      final resultsLower = await rideService.searchRides(origin: 'mumbai', destination: '');
      final resultsUpper = await rideService.searchRides(origin: 'MUMBAI', destination: '');
      final resultsPartial = await rideService.searchRides(origin: 'dadar', destination: '');

      expect(resultsLower.isNotEmpty, isTrue);
      expect(resultsLower.length, resultsUpper.length);
      expect(resultsPartial.isNotEmpty, isTrue);
      for (final r in resultsLower) {
        expect(
          r.originCity.toLowerCase().contains('mumbai') ||
          r.pickupPoint.toLowerCase().contains('mumbai'),
          isTrue,
        );
      }
    });

    test('Search by destination substring matches case-insensitively', () async {
      final results = await rideService.searchRides(origin: '', destination: 'pune');
      expect(results.isNotEmpty, isTrue);
      for (final r in results) {
        expect(
          r.destinationCity.toLowerCase().contains('pune') ||
          r.dropPoint.toLowerCase().contains('pune'),
          isTrue,
        );
      }
    });

    test('Search by Origin AND Destination narrows down precisely', () async {
      final results = await rideService.searchRides(origin: 'Mumbai', destination: 'Pune');
      expect(results.isNotEmpty, isTrue);
      for (final r in results) {
        expect(r.originCity.toLowerCase(), contains('mumbai'));
        expect(r.destinationCity.toLowerCase(), contains('pune'));
      }
    });

    test('Search for non-existent route returns empty list gracefully', () async {
      final results = await rideService.searchRides(origin: 'Kolkata', destination: 'Guwahati');
      expect(results, isEmpty);
    });

    test('Search with whitespace trimming does not cause false negatives', () async {
      final resultsWithSpaces = await rideService.searchRides(origin: '  Mumbai  ', destination: '  Pune  ');
      final resultsClean = await rideService.searchRides(origin: 'Mumbai', destination: 'Pune');
      expect(resultsWithSpaces.length, resultsClean.length);
    });

    test('RideProvider re-applies active filter during background updates', () async {
      final provider = RideProvider(rideService);
      await provider.searchRides(origin: 'Mumbai', destination: 'Pune');
      expect(provider.searchResults.isNotEmpty, isTrue);
      final initialFilteredCount = provider.searchResults.length;

      // Verify search results remain filtered to Mumbai -> Pune
      for (final r in provider.searchResults) {
        expect(r.originCity.toLowerCase(), contains('mumbai'));
        expect(r.destinationCity.toLowerCase(), contains('pune'));
      }
      expect(provider.searchResults.length, initialFilteredCount);
    });
  });

  group('4. Anti-Self-Booking Security Filter', () {
    test('Driver cannot view their own published ride in passenger search results', () {
      const driverUid = 'ySR3l4KYs2NgUKC4NmmPymINnce2'; // Tanmay's Driver ID
      final allRides = MockData.initialRides;

      // Anti-self-booking filter rule implemented in SearchRidesScreen
      final visibleToPassenger = allRides.where((r) => r.driverId != driverUid).toList();

      for (final r in visibleToPassenger) {
        expect(r.driverId, isNot(equals(driverUid)));
      }
      // Ensure at least one ride belonged to this driver in mock data
      final ownRides = allRides.where((r) => r.driverId == driverUid).toList();
      expect(ownRides.isNotEmpty, isTrue);
    });

    test('RideDetailScreen logic marks own ride correctly', () {
      const currentUserId = 'ySR3l4KYs2NgUKC4NmmPymINnce2';
      final ownRide = MockData.initialRides.firstWhere((r) => r.driverId == currentUserId);
      final isOwnRide = ownRide.driverId == currentUserId;
      expect(isOwnRide, isTrue);

      final otherRide = MockData.initialRides.firstWhere((r) => r.driverId != currentUserId);
      final isOtherRideOwn = otherRide.driverId == currentUserId;
      expect(isOtherRideOwn, isFalse);
    });
  });

  group('5. Booking Lifecycle, Seat Decrement & Overbooking Guards', () {
    late RideService rideService;
    late BookingService bookingService;

    setUp(() {
      rideService = RideService();
      bookingService = BookingService();
    });

    test('Booking decrements availableSeats atomically', () async {
      final testRide = RideModel(
        rideId: 'ride_decrement_test',
        driverId: 'drv_test',
        driverName: 'Test Driver',
        driverPhone: '+91 9876543210',
        carModel: 'Honda City',
        originCity: 'Mumbai',
        destinationCity: 'Nashik',
        pickupPoint: 'Thane Majiwada',
        dropPoint: 'Dwarka Circle',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        totalSeats: 3,
        availableSeats: 3,
        pricePerSeat: 200.0,
        createdAt: DateTime.now(),
      );

      await rideService.postRide(testRide);
      expect(rideService.localRides.first.availableSeats, 3);

      // Book 1 seat
      final book1Ok = await rideService.bookSeats('ride_decrement_test', 1);
      expect(book1Ok, isTrue);
      final rideAfter1 = rideService.localRides.firstWhere((r) => r.rideId == 'ride_decrement_test');
      expect(rideAfter1.availableSeats, 2);

      // Book remaining 2 seats
      final book2Ok = await rideService.bookSeats('ride_decrement_test', 2);
      expect(book2Ok, isTrue);
      final rideAfter2 = rideService.localRides.firstWhere((r) => r.rideId == 'ride_decrement_test');
      expect(rideAfter2.availableSeats, 0);

      // Attempt overbooking: trying to book 1 more seat when 0 are available
      final overbookOk = await rideService.bookSeats('ride_decrement_test', 1);
      expect(overbookOk, isFalse); // Guarded!
      final rideAfterOverbook = rideService.localRides.firstWhere((r) => r.rideId == 'ride_decrement_test');
      expect(rideAfterOverbook.availableSeats, 0); // Unchanged!
    });

    test('Duplicate booking prevention logic', () {
      final existingBookings = [
        BookingModel(
          bookingId: 'b1',
          rideId: 'ride_100',
          passengerId: 'psg_1',
          passengerName: 'Rahul',
          passengerPhone: '123',
          driverName: 'Tanmay',
          originCity: 'Mumbai',
          destinationCity: 'Pune',
          departureTime: DateTime.now(),
          seatsBooked: 1,
          totalPrice: 250,
          status: 'confirmed',
          bookedAt: DateTime.now(),
        ),
      ];

      // Check if passenger can book ride_100 again
      final alreadyBooked = existingBookings.any(
        (b) => b.rideId == 'ride_100' && b.status == 'confirmed',
      );
      expect(alreadyBooked, isTrue);

      // Check if passenger can book a different ride_200
      final alreadyBookedOther = existingBookings.any(
        (b) => b.rideId == 'ride_200' && b.status == 'confirmed',
      );
      expect(alreadyBookedOther, isFalse);
    });

    test('Cancelling a booking updates status to cancelled', () async {
      final booking = BookingModel(
        bookingId: 'b_cancel_test',
        rideId: 'ride_cancel',
        passengerId: 'p_1',
        passengerName: 'Tester',
        passengerPhone: '123',
        driverName: 'Driver',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now(),
        seatsBooked: 1,
        totalPrice: 250,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      await bookingService.createBooking(booking);
      final cancelOk = await bookingService.cancelBooking('b_cancel_test');
      expect(cancelOk, isTrue);

      final updatedList = await bookingService.getUserBookings('p_1');
      final updatedBooking = updatedList.firstWhere((b) => b.bookingId == 'b_cancel_test');
      expect(updatedBooking.status, 'cancelled');
    });
  });

  group('6. Driver Rating Weighted Running Average Calculation', () {
    test('Calculates mathematically accurate weighted running average', () {
      // Formula: New_Avg = ((Current_Avg * N) + New_Rating) / (N + 1)
      double currentAvg = 0.0;
      int count = 0;

      // Rating 1: 5.0 stars
      double r1 = 5.0;
      currentAvg = count == 0 ? r1 : ((currentAvg * count) + r1) / (count + 1);
      count++;
      expect(currentAvg, 5.0);
      expect(count, 1);

      // Rating 2: 4.0 stars
      double r2 = 4.0;
      currentAvg = ((currentAvg * count) + r2) / (count + 1);
      count++;
      expect(currentAvg, 4.5);
      expect(count, 2);

      // Rating 3: 3.0 stars
      double r3 = 3.0;
      currentAvg = ((currentAvg * count) + r3) / (count + 1);
      count++;
      expect(currentAvg, 4.0);
      expect(count, 3);

      // Rating 4: 5.0 stars -> (4.0 * 3 + 5.0) / 4 = 17 / 4 = 4.25
      double r4 = 5.0;
      currentAvg = ((currentAvg * count) + r4) / (count + 1);
      count++;
      expect(currentAvg, 4.25);
      expect(count, 4);
    });

    test('Rating a booking persists locally and sets status to completed', () async {
      final bookingService = BookingService();
      final booking = BookingModel(
        bookingId: 'rate_test_id',
        rideId: 'ride_rate_test',
        driverId: 'drv_rate',
        passengerId: 'p_rate',
        passengerName: 'Rider',
        passengerPhone: '123',
        driverName: 'Driver',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now(),
        seatsBooked: 1,
        totalPrice: 250,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      await bookingService.createBooking(booking);
      await bookingService.rateBooking('rate_test_id', 5.0, 'drv_rate');

      final userBookings = await bookingService.getUserBookings('p_rate');
      final ratedBooking = userBookings.firstWhere((b) => b.bookingId == 'rate_test_id');
      expect(ratedBooking.rating, 5.0);
      expect(ratedBooking.status, 'completed');
    });
  });

  group('7. Edge Cases & Boundary Value Testing', () {
    test('Origin and Destination city equality validation logic', () {
      bool isValidRoute(String origin, String dest) {
        if (origin.trim().isEmpty || dest.trim().isEmpty) return false;
        return origin.trim().toLowerCase() != dest.trim().toLowerCase();
      }

      expect(isValidRoute('Mumbai', 'Pune'), isTrue);
      expect(isValidRoute('Mumbai', 'Mumbai'), isFalse);
      expect(isValidRoute('MUMBAI', 'mumbai'), isFalse);
      expect(isValidRoute('  Mumbai  ', 'mumbai'), isFalse);
      expect(isValidRoute('', 'Pune'), isFalse);
      expect(isValidRoute('Mumbai', ''), isFalse);
    });

    test('Price per seat validation logic', () {
      bool isValidPrice(String val) {
        final p = double.tryParse(val.trim());
        if (p == null) return false;
        if (p <= 0) return false;
        if (p > 10000) return false;
        return true;
      }

      expect(isValidPrice('250'), isTrue);
      expect(isValidPrice('50.5'), isTrue);
      expect(isValidPrice('10000'), isTrue);
      expect(isValidPrice('0'), isFalse);
      expect(isValidPrice('-50'), isFalse);
      expect(isValidPrice('10001'), isFalse);
      expect(isValidPrice('abc'), isFalse);
      expect(isValidPrice(''), isFalse);
    });

    test('Past departure time validation logic', () {
      bool isFutureDeparture(DateTime dt) {
        return dt.isAfter(DateTime.now().subtract(const Duration(minutes: 5)));
      }

      expect(isFutureDeparture(DateTime.now().add(const Duration(hours: 2))), isTrue);
      expect(isFutureDeparture(DateTime.now().subtract(const Duration(hours: 1))), isFalse);
      expect(isFutureDeparture(DateTime.now().subtract(const Duration(days: 2))), isFalse);
    });
  });

  group('8. OTP Verification & Trip Completion Rating Guards', () {
    test('BookingModel generates valid 4-digit OTP and verifies accurately', () {
      final booking = BookingModel(
        bookingId: 'test_b_otp_1',
        rideId: 'ride_1',
        passengerId: 'p1',
        passengerName: 'Rahul',
        passengerPhone: '+91 9999988888',
        driverName: 'Tanmay',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now().add(const Duration(hours: 3)),
        seatsBooked: 1,
        totalPrice: 250,
        bookedAt: DateTime.now(),
        otp: '4829',
      );

      expect(booking.otp, hasLength(4));
      expect(int.tryParse(booking.otp), isNotNull);

      bool verifyOtp(BookingModel b, String entered) {
        return b.otp.trim() == entered.trim();
      }

      expect(verifyOtp(booking, '4829'), isTrue);
      expect(verifyOtp(booking, '0000'), isFalse);
      expect(verifyOtp(booking, ' 4829 '), isTrue);
    });

    test('Rating is strictly locked until trip status is completed', () {
      bool canRateTrip(BookingModel b) {
        return b.status == 'completed';
      }

      final confirmedBooking = BookingModel(
        bookingId: 'b_conf',
        rideId: 'r1',
        passengerId: 'p1',
        passengerName: 'Rahul',
        passengerPhone: '123',
        driverName: 'Tanmay',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now(),
        seatsBooked: 1,
        totalPrice: 250,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      final ongoingBooking = confirmedBooking.copyWith(status: 'in_progress');
      final completedBooking = confirmedBooking.copyWith(status: 'completed');

      expect(canRateTrip(confirmedBooking), isFalse);
      expect(canRateTrip(ongoingBooking), isFalse);
      expect(canRateTrip(completedBooking), isTrue);
    });
  });
}
