import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/models/ride_model.dart';
import 'package:commute_share/models/booking_model.dart';
import 'package:commute_share/services/ride_service.dart';
import 'package:commute_share/services/booking_service.dart';
import 'package:commute_share/providers/ride_provider.dart';
import 'package:commute_share/providers/booking_provider.dart';

void main() {
  group('Real-Time Booking & Driver Ride Persistence Tests', () {
    late RideService rideService;
    late BookingService bookingService;
    late RideProvider rideProvider;
    late BookingProvider bookingProvider;

    setUp(() {
      rideService = RideService();
      bookingService = BookingService();
      rideProvider = RideProvider(rideService);
      bookingProvider = BookingProvider(bookingService);
    });

    test('getAllRides returns all rides regardless of status (scheduled, ongoing, completed)', () async {
      final ongoingRide = RideModel(
        rideId: 'test_ongoing_ride',
        driverId: 'drv_tanmay',
        driverName: 'Tanmay Bange',
        driverPhone: '+91 9876543210',
        carModel: 'Honda City',
        originCity: 'Pune',
        destinationCity: 'Latur',
        pickupPoint: 'Wakad Bridge',
        dropPoint: 'Shivaji Chowk',
        departureTime: DateTime.now().add(const Duration(hours: 2)),
        totalSeats: 3,
        availableSeats: 0, // Fully booked
        pricePerSeat: 450,
        notes: '',
        status: 'ongoing', // Started
        createdAt: DateTime.now(),
      );

      await rideService.postRide(ongoingRide);
      final allRides = await rideService.getAllRides();

      // Driver ride must be in allRides even though availableSeats is 0 and status is ongoing!
      final match = allRides.where((r) => r.rideId == 'test_ongoing_ride').toList();
      expect(match.isNotEmpty, isTrue);
      expect(match.first.status, equals('ongoing'));
      expect(match.first.availableSeats, equals(0));
    });

    test('Driver trips view retains published rides across reloads and status transitions', () async {
      final driverId = 'ySR3l4KYs2NgUKC4NmmPymINnce2';
      final ride = RideModel(
        rideId: 'driver_reload_test_1',
        driverId: driverId,
        driverName: 'Tanmay Bange',
        driverPhone: '+91 9876543210',
        carModel: 'Honda City (MH-01-AB-1234)',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        pickupPoint: 'Dadar TT Circle',
        dropPoint: 'Wakad Bridge',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        totalSeats: 3,
        availableSeats: 3,
        pricePerSeat: 250,
        notes: 'AC carpool',
        status: 'scheduled',
        createdAt: DateTime.now(),
      );

      await rideProvider.postRide(ride);

      // Simulate browser refresh by calling loadRides()
      await rideProvider.loadRides();

      // Filter as done in MyTripsScreen for driver
      final driverRides = rideProvider.rides.where((r) => r.driverId == driverId).toList();
      expect(driverRides.any((r) => r.rideId == 'driver_reload_test_1'), isTrue);

      // Mark ride as ongoing
      await rideProvider.updateRideStatus('driver_reload_test_1', 'ongoing');
      await rideProvider.loadRides();

      // Must STILL be in driver's rides list after starting
      final updatedDriverRides = rideProvider.rides.where((r) => r.driverId == driverId).toList();
      expect(updatedDriverRides.any((r) => r.rideId == 'driver_reload_test_1'), isTrue);
      expect(updatedDriverRides.firstWhere((r) => r.rideId == 'driver_reload_test_1').status, equals('ongoing'));

      // Restore to scheduled state so passenger search can display it
      await rideProvider.updateRideStatus('driver_reload_test_1', 'scheduled');
    });

    test('BookingProvider rebuilds rideBookings cache instantly when a passenger reserves a seat', () async {
      const targetRideId = 'ride_live_manifest_test';
      final newBooking = BookingModel(
        bookingId: 'b_live_manifest_1',
        rideId: targetRideId,
        driverId: 'ySR3l4KYs2NgUKC4NmmPymINnce2',
        driverName: 'Tanmay Bange',
        passengerId: 'p_rahul_live',
        passengerName: 'Rahul Sharma',
        passengerPhone: '+91 9123456780',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        seatsBooked: 1,
        totalPrice: 250,
        status: 'confirmed',
        bookedAt: DateTime.now(),
        otp: '5432',
      );

      // Before booking: manifest is empty
      expect(bookingProvider.getBookingsForRide(targetRideId).isEmpty, isTrue);

      // Passenger books
      final success = await bookingProvider.createBooking(newBooking);
      expect(success, isTrue);

      // Driver's cached manifest updates automatically without refresh!
      final manifest = bookingProvider.getBookingsForRide(targetRideId);
      expect(manifest.length, equals(1));
      expect(manifest.first.passengerName, equals('Rahul Sharma'));
      expect(manifest.first.otp, equals('5432'));
      expect(manifest.first.status, equals('confirmed'));
    });

    test('OTP verification directly updates booking status to in_progress for driver boarding', () async {
      final booking = BookingModel(
        bookingId: 'b_otp_live_test',
        rideId: 'ride_otp_test',
        driverId: 'ySR3l4KYs2NgUKC4NmmPymINnce2',
        driverName: 'Tanmay Bange',
        passengerId: 'p_rahul_otp',
        passengerName: 'Rahul Sharma',
        passengerPhone: '+91 9123456780',
        originCity: 'Pune',
        destinationCity: 'Latur',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        seatsBooked: 2,
        totalPrice: 900,
        status: 'confirmed',
        bookedAt: DateTime.now(),
        otp: '7890',
      );

      await bookingProvider.createBooking(booking);

      // Wrong OTP rejected
      final wrongRes = await bookingProvider.verifyOtp('b_otp_live_test', '1111');
      expect(wrongRes, isFalse);

      // Correct OTP verified
      final correctRes = await bookingProvider.verifyOtp('b_otp_live_test', '7890');
      expect(correctRes, isTrue);

      // Check updated status
      final manifest = bookingProvider.getBookingsForRide('ride_otp_test');
      expect(manifest.first.status, equals('in_progress'));
    });
  });
}
