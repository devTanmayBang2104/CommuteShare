import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:commute_share/models/user_model.dart';
import 'package:commute_share/models/ride_model.dart';
import 'package:commute_share/models/booking_model.dart';
import 'package:commute_share/theme/app_theme.dart';
import 'package:commute_share/utils/osm_coordinates.dart';
import 'package:commute_share/services/ride_service.dart';
import 'package:commute_share/services/booking_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  // =========================================================================
  // GROUP 1: USER MODEL SERIALIZATION & IMMUTABILITY (TESTS 1-4)
  // =========================================================================
  group('1. UserModel Serialization, Immutability & Null Safety', () {
    test('Test 1: UserModel.toMap produces exact schema keys and formatted dates', () {
      final now = DateTime(2026, 11, 19, 10, 0);
      final user = UserModel(
        uid: 'usr_map_1',
        fullName: 'Aarav Mehta',
        email: 'aarav@vjti.ac.in',
        phone: '+91 9876500001',
        userRole: 'driver',
        carModel: 'Tata Nexon EV',
        carPlate: 'MH-03-EV-1234',
        rating: 4.85,
        totalRides: 14,
        createdAt: now,
      );

      final map = user.toMap();
      expect(map['uid'], equals('usr_map_1'));
      expect(map['fullName'], equals('Aarav Mehta'));
      expect(map['email'], equals('aarav@vjti.ac.in'));
      expect(map['phone'], equals('+91 9876500001'));
      expect(map['userRole'], equals('driver'));
      expect(map['carModel'], equals('Tata Nexon EV'));
      expect(map['carPlate'], equals('MH-03-EV-1234'));
      expect(map['rating'], equals(4.85));
      expect(map['totalRides'], equals(14));
      expect(map['createdAt'], equals(now.toIso8601String()));
    });

    test('Test 2: UserModel.fromMap handles missing docId, null car details, and defaults', () {
      final rawMap = {
        'fullName': 'Pooja Kulkarni',
        'email': 'pooja@vjti.ac.in',
        'phone': '+91 9876500002',
        // userRole missing -> defaults to 'both'
        // rating missing -> defaults to 5.0
        // totalRides missing -> defaults to 0
      };

      final user = UserModel.fromMap(rawMap, docId: 'doc_override_123');
      expect(user.uid, equals('doc_override_123'));
      expect(user.fullName, equals('Pooja Kulkarni'));
      expect(user.userRole, equals('both'));
      expect(user.carModel, isNull);
      expect(user.carPlate, isNull);
      expect(user.rating, equals(5.0));
      expect(user.totalRides, equals(0));
      expect(user.createdAt, isA<DateTime>());
    });

    test('Test 3: UserModel.copyWith correctly clears car details when clearCarModel is true', () {
      final driver = UserModel(
        uid: 'drv_clear_1',
        fullName: 'Driver Turning Passenger',
        email: 'clear@vjti.ac.in',
        phone: '+91 9876500003',
        userRole: 'driver',
        carModel: 'Honda Civic',
        carPlate: 'MH-04-AB-5678',
        createdAt: DateTime.now(),
      );

      final passenger = driver.copyWith(
        userRole: 'passenger',
        clearCarModel: true,
        clearCarPlate: true,
      );

      expect(passenger.userRole, equals('passenger'));
      expect(passenger.carModel, isNull);
      expect(passenger.carPlate, isNull);
      expect(passenger.fullName, equals('Driver Turning Passenger'));
      expect(passenger.uid, equals('drv_clear_1'));
    });

    test('Test 4: UserModel.copyWith updates phone and role while preserving other attributes', () {
      final original = UserModel(
        uid: 'user_orig',
        fullName: 'Kunal Verma',
        email: 'kunal@vjti.ac.in',
        phone: '+91 9800000000',
        userRole: 'passenger',
        rating: 4.7,
        totalRides: 8,
        createdAt: DateTime(2026, 1, 1),
      );

      final updated = original.copyWith(
        phone: '+91 9811111111',
        rating: 4.9,
      );

      expect(updated.phone, equals('+91 9811111111'));
      expect(updated.rating, equals(4.9));
      expect(updated.fullName, equals(original.fullName));
      expect(updated.email, equals(original.email));
      expect(updated.totalRides, equals(8));
      expect(updated.createdAt, equals(DateTime(2026, 1, 1)));
    });
  });

  // =========================================================================
  // GROUP 2: APP THEME MATERIAL 3 DESIGN TOKENS (TESTS 5-7)
  // =========================================================================
  group('2. AppTheme & Material 3 Tokens Verification', () {
    test('Test 5: AppTheme initializes Material 3 with proper primary teal and secondary blue palette', () {
      final theme = AppTheme.lightTheme;
      expect(theme.useMaterial3, isTrue);
      expect(AppTheme.primary, equals(const Color(0xFF0D9488))); // Teal
      expect(AppTheme.secondary, equals(const Color(0xFF0284C7))); // Ocean Blue
      expect(AppTheme.accent, equals(const Color(0xFFF59E0B))); // Amber
      expect(theme.colorScheme.primary, equals(AppTheme.primary));
    });

    test('Test 6: AppTheme card shadows and elevated shadows provide correct elevation metrics', () {
      final cardShadows = AppTheme.cardShadow;
      expect(cardShadows.length, equals(2));
      expect(cardShadows[0].blurRadius, equals(14));
      expect(cardShadows[0].offset, equals(const Offset(0, 4)));

      final elevated = AppTheme.elevatedShadow;
      expect(elevated.length, equals(1));
      expect(elevated[0].blurRadius, equals(20));
      expect(elevated[0].offset, equals(const Offset(0, 8)));
    });

    test('Test 7: AppTheme navigationBarTheme applies distinct styles for selected vs unselected states', () {
      final navTheme = AppTheme.lightTheme.navigationBarTheme;
      expect(navTheme.height, equals(70));
      expect(navTheme.backgroundColor, equals(Colors.white));

      final selectedStyle = navTheme.labelTextStyle?.resolve({WidgetState.selected});
      final unselectedStyle = navTheme.labelTextStyle?.resolve({});

      expect(selectedStyle?.fontWeight, equals(FontWeight.w700));
      expect(selectedStyle?.color, equals(AppTheme.primaryDark));
      expect(unselectedStyle?.fontWeight, equals(FontWeight.w500));
      expect(unselectedStyle?.color, equals(AppTheme.textSecondary));
    });
  });

  // =========================================================================
  // GROUP 3: OPENSTREETMAP GEO SERVICE & MATHEMATICAL FUNCTIONS (TESTS 8-18)
  // =========================================================================
  group('3. OpenStreetMap Coordinates & Dynamic Geocoding Math', () {
    test('Test 8: OsmGeoService.calculateDistanceKm returns exactly 0.0 for identical coordinates', () {
      const lat = 18.5204;
      const lon = 73.8567;
      final dist = OsmGeoService.calculateDistanceKm(lat, lon, lat, lon);
      expect(dist, closeTo(0.0, 0.0001));
    });

    test('Test 9: OsmGeoService.formatDistance properly formats integer distance with unit', () {
      expect(OsmGeoService.formatDistance(0.0), equals('0 km'));
      expect(OsmGeoService.formatDistance(148.4), equals('148 km'));
      expect(OsmGeoService.formatDistance(450.9), equals('451 km'));
    });

    test('Test 10: OsmGeoService.estimateDuration returns 0 min for zero or negative distance', () {
      expect(OsmGeoService.estimateDuration(0.0), equals('0 min'));
      expect(OsmGeoService.estimateDuration(-10.0), equals('0 min'));
    });

    test('Test 11: OsmGeoService.estimateDuration formats sub-hour transit time in minutes only', () {
      // 25 km at 55 km/h -> ~27 minutes
      final dur = OsmGeoService.estimateDuration(25.0);
      expect(dur, contains('mins'));
      expect(dur.contains('hr'), isFalse);
    });

    test('Test 12: OsmGeoService.estimateDuration formats multi-hour transit with hours and minutes', () {
      // 145 km at 55 km/h -> ~2 hrs 38 min
      final dur = OsmGeoService.estimateDuration(145.0);
      expect(dur, contains('hrs'));
      expect(dur, contains('min'));
    });

    test('Test 13: OsmGeoService.calculateCorridorZoom scales dynamically across all 7 distance thresholds', () {
      // < 5 km -> Zoom 14
      expect(OsmGeoService.calculateCorridorZoom(18.52, 73.85, 18.53, 73.85), equals(14));
      // < 15 km -> Zoom 13
      expect(OsmGeoService.calculateCorridorZoom(18.52, 73.85, 18.60, 73.85), equals(13));
      // < 35 km -> Zoom 11
      expect(OsmGeoService.calculateCorridorZoom(18.52, 73.85, 18.75, 73.85), equals(11));
      // < 80 km -> Zoom 10
      expect(OsmGeoService.calculateCorridorZoom(18.52, 73.85, 19.10, 73.85), equals(10));
      // < 180 km -> Zoom 9 (Mumbai to Pune)
      expect(OsmGeoService.calculateCorridorZoom(19.01, 72.84, 18.59, 73.76), equals(9));
      // < 350 km -> Zoom 8 (Pune to Kolhapur/Solapur)
      expect(OsmGeoService.calculateCorridorZoom(18.52, 73.85, 16.70, 74.24), equals(8));
      // >= 350 km -> Zoom 7 (Mumbai to Nagpur)
      expect(OsmGeoService.calculateCorridorZoom(19.07, 72.87, 21.14, 79.08), equals(7));
    });

    test('Test 14: OsmGeoService.lonToPixelX & latToPixelY compute accurate pixel space coordinates', () {
      final px = OsmGeoService.lonToPixelX(72.8478, 10);
      final py = OsmGeoService.latToPixelY(19.0178, 10);
      expect(px, greaterThan(0));
      expect(py, greaterThan(0));
      // Verify relationship with Tile indices: TileX == floor(PixelX / 256)
      final tileX = OsmGeoService.lonToTileX(72.8478, 10);
      final tileY = OsmGeoService.latToTileY(19.0178, 10);
      expect((px / 256.0).floor(), equals(tileX));
      expect((py / 256.0).floor(), equals(tileY));
    });

    test('Test 15: OsmGeoService.getOsmTileUrl formats valid OpenStreetMap tile server URLs', () {
      final url = OsmGeoService.getOsmTileUrl(12, 2874, 1821);
      expect(url, equals('https://tile.openstreetmap.org/12/2874/1821.png'));
    });

    test('Test 16: OsmGeoService.getOsmDirectionsUrl generates valid OSRM routing navigation URLs', () {
      const origin = OsmLocation(
        title: 'Mumbai',
        city: 'Mumbai',
        specificPoint: 'Dadar',
        lat: 19.0178,
        lon: 72.8478,
        landmark: 'Dadar TT',
        formattedAddress: 'Dadar, Mumbai',
      );
      const destination = OsmLocation(
        title: 'Pune',
        city: 'Pune',
        specificPoint: 'Wakad',
        lat: 18.5987,
        lon: 73.7681,
        landmark: 'Wakad Bridge',
        formattedAddress: 'Wakad, Pune',
      );

      final url = OsmGeoService.getOsmDirectionsUrl(origin, destination);
      expect(url, contains('fossgis_osrm_car'));
      expect(url, contains('route=19.0178%2C72.8478%3B18.5987%2C73.7681'));
    });

    test('Test 17: OsmGeoService.getOsmPointUrl generates valid OpenStreetMap pin location URLs', () {
      const loc = OsmLocation(
        title: 'Latur',
        city: 'Latur',
        specificPoint: 'Shivaji Chowk',
        lat: 18.3989,
        lon: 76.5636,
        landmark: 'Main Chowk',
        formattedAddress: 'Shivaji Chowk, Latur',
      );

      final url = OsmGeoService.getOsmPointUrl(loc, zoom: 16);
      expect(url, contains('mlat=18.3989'));
      expect(url, contains('mlon=76.5636'));
      expect(url, contains('#map=16/18.3989/76.5636'));
    });

    test('Test 18: OsmGeoService.resolveLocation fallback guarantees coordinates within Maharashtra bounding box', () {
      // Pass completely unknown city
      final fallback = OsmGeoService.resolveLocation('UnknownRemoteVillage', 'Corner Stop');
      expect(fallback.city, equals('UnknownRemoteVillage'));
      expect(fallback.lat, greaterThanOrEqualTo(18.5));
      expect(fallback.lat, lessThanOrEqualTo(20.5));
      expect(fallback.lon, greaterThanOrEqualTo(73.5));
      expect(fallback.lon, lessThanOrEqualTo(75.5));
      expect(fallback.coordinateDisplay, contains('° N'));
    });
  });

  // =========================================================================
  // GROUP 4: RIDE & BOOKING SERVICE CRUD EXTENSIONS (TESTS 19-23)
  // =========================================================================
  group('4. RideService & BookingService Extended CRUD Operations', () {
    late RideService rideService;
    late BookingService bookingService;

    setUp(() {
      rideService = RideService();
      bookingService = BookingService();
    });

    test('Test 19: RideService.deleteRide removes ride from local cache and returns true', () async {
      final ride = RideModel(
        rideId: 'ride_to_delete_99',
        driverId: 'drv_del',
        driverName: 'Driver Delete',
        driverPhone: '+91 9999000099',
        carModel: 'Maruti Alto',
        originCity: 'Pune',
        destinationCity: 'Satara',
        pickupPoint: 'Katraj',
        dropPoint: 'Satara Stand',
        departureTime: DateTime.now().add(const Duration(days: 2)),
        totalSeats: 3,
        availableSeats: 3,
        pricePerSeat: 200,
        notes: '',
        status: 'scheduled',
        createdAt: DateTime.now(),
      );

      await rideService.postRide(ride);
      var all = await rideService.getAllRides();
      expect(all.any((r) => r.rideId == 'ride_to_delete_99'), isTrue);

      final deleted = await rideService.deleteRide('ride_to_delete_99');
      expect(deleted, isTrue);

      all = await rideService.getAllRides();
      expect(all.any((r) => r.rideId == 'ride_to_delete_99'), isFalse);
    });

    test('Test 20: RideService.deleteRide on non-existent rideId handles gracefully as idempotent deletion', () async {
      final res = await rideService.deleteRide('non_existent_ride_uuid_404');
      expect(res, isTrue, reason: 'Idempotent deletion succeeds cleanly without crashing');
      final all = await rideService.getAllRides();
      expect(all.any((r) => r.rideId == 'non_existent_ride_uuid_404'), isFalse);
    });

    test('Test 21: RideService.getRidesByDriver isolates rides published by specific driver', () async {
      final ride1 = RideModel(
        rideId: 'driver_filter_r1',
        driverId: 'drv_unique_alpha',
        driverName: 'Alpha Driver',
        driverPhone: '+91 9000000001',
        carModel: 'Honda City',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        pickupPoint: 'Dadar',
        dropPoint: 'Wakad',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        totalSeats: 4,
        availableSeats: 4,
        pricePerSeat: 350,
        notes: '',
        status: 'scheduled',
        createdAt: DateTime.now(),
      );

      final ride2 = RideModel(
        rideId: 'driver_filter_r2',
        driverId: 'drv_unique_beta',
        driverName: 'Beta Driver',
        driverPhone: '+91 9000000002',
        carModel: 'Hyundai Creta',
        originCity: 'Pune',
        destinationCity: 'Nashik',
        pickupPoint: 'Bhosari',
        dropPoint: 'CBS',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        totalSeats: 3,
        availableSeats: 3,
        pricePerSeat: 300,
        notes: '',
        status: 'scheduled',
        createdAt: DateTime.now(),
      );

      await rideService.postRide(ride1);
      await rideService.postRide(ride2);

      final alphaRides = await rideService.getRidesByDriver('drv_unique_alpha');
      expect(alphaRides.length, equals(1));
      expect(alphaRides.first.rideId, equals('driver_filter_r1'));

      final nonExistentRides = await rideService.getRidesByDriver('drv_no_rides_ever');
      expect(nonExistentRides, isEmpty);
    });

    test('Test 22: BookingService.getBookingsForRide excludes cancelled bookings from ride passenger roster', () async {
      const rideId = 'roster_ride_target';

      final activeBooking = BookingModel(
        bookingId: 'roster_b_active',
        rideId: rideId,
        driverId: 'drv_roster',
        passengerId: 'psg_active',
        passengerName: 'Active Passenger',
        passengerPhone: '+91 9999900001',
        driverName: 'Roster Driver',
        originCity: 'Pune',
        destinationCity: 'Latur',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        seatsBooked: 1,
        totalPrice: 450,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      final cancelledBooking = BookingModel(
        bookingId: 'roster_b_cancelled',
        rideId: rideId,
        driverId: 'drv_roster',
        passengerId: 'psg_cancelled',
        passengerName: 'Cancelled Passenger',
        passengerPhone: '+91 9999900002',
        driverName: 'Roster Driver',
        originCity: 'Pune',
        destinationCity: 'Latur',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        seatsBooked: 1,
        totalPrice: 450,
        status: 'cancelled',
        bookedAt: DateTime.now(),
      );

      await bookingService.createBooking(activeBooking);
      await bookingService.createBooking(cancelledBooking);

      final roster = await bookingService.getBookingsForRide(rideId);
      expect(roster.length, equals(1));
      expect(roster.first.bookingId, equals('roster_b_active'));
      expect(roster.any((b) => b.bookingId == 'roster_b_cancelled'), isFalse);
    });

    test('Test 23: BookingService.updateBookingStatus updates status in memory and storage', () async {
      final booking = BookingModel(
        bookingId: 'b_status_update_test',
        rideId: 'r_dummy',
        driverId: 'd_dummy',
        passengerId: 'p_dummy',
        passengerName: 'Status User',
        passengerPhone: '+91 9876543210',
        driverName: 'Status Driver',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        departureTime: DateTime.now().add(const Duration(hours: 3)),
        seatsBooked: 1,
        totalPrice: 300,
        status: 'confirmed',
        bookedAt: DateTime.now(),
      );

      await bookingService.createBooking(booking);

      final ok = await bookingService.updateBookingStatus('b_status_update_test', 'in_progress');
      expect(ok, isTrue);

      final userBookings = await bookingService.getUserBookings('p_dummy');
      final updated = userBookings.firstWhere((b) => b.bookingId == 'b_status_update_test');
      expect(updated.status, equals('in_progress'));
    });
  });

  // =========================================================================
  // GROUP 5: CLIENT VALIDATION & CONCURRENCY RESILIENCE (TESTS 24-25)
  // =========================================================================
  group('5. Client Form Validation & Concurrent Reservation Resilience', () {
    test('Test 24: Client email & password validation enforces syntax and minimum lengths', () {
      bool isValidEmail(String email) {
        final regex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
        return regex.hasMatch(email.trim());
      }

      bool isValidPassword(String password) {
        return password.trim().length >= 6;
      }

      // Email checks
      expect(isValidEmail('tanmay.driver@vjti.ac.in'), isTrue);
      expect(isValidEmail('rahul.passenger@gmail.com'), isTrue);
      expect(isValidEmail('invalid-email-without-at'), isFalse);
      expect(isValidEmail('test@'), isFalse);
      expect(isValidEmail('@vjti.ac.in'), isFalse);

      // Password checks
      expect(isValidPassword('password123'), isTrue);
      expect(isValidPassword('123456'), isTrue);
      expect(isValidPassword('12345'), isFalse, reason: 'Passwords under 6 chars must be rejected');
      expect(isValidPassword(''), isFalse);
    });

    test('Test 25: Concurrent async seat bookings ensure atomic safety without negative seats', () async {
      final rideService = RideService();
      final ride = RideModel(
        rideId: 'concurrent_stress_ride',
        driverId: 'drv_concurrent',
        driverName: 'Concurrent Driver',
        driverPhone: '+91 9888800000',
        carModel: 'Honda City',
        originCity: 'Mumbai',
        destinationCity: 'Pune',
        pickupPoint: 'Dadar',
        dropPoint: 'Wakad',
        departureTime: DateTime.now().add(const Duration(days: 1)),
        totalSeats: 3,
        availableSeats: 2, // Only 2 seats available
        pricePerSeat: 300,
        notes: '',
        status: 'scheduled',
        createdAt: DateTime.now(),
      );

      await rideService.postRide(ride);

      // 3 concurrent booking requests each asking for 1 seat simultaneously (Total requested = 3 > Available = 2)
      final results = await Future.wait([
        rideService.bookSeats(ride.rideId, 1),
        rideService.bookSeats(ride.rideId, 1),
        rideService.bookSeats(ride.rideId, 1),
      ]);

      // Exactly 2 must succeed and 1 must fail
      final successes = results.where((r) => r == true).length;
      final failures = results.where((r) => r == false).length;

      expect(successes, equals(2), reason: 'Only available seats (2) should be booked');
      expect(failures, equals(1), reason: 'Excess seat request must be rejected');

      final finalRide = (await rideService.getAllRides()).firstWhere((r) => r.rideId == ride.rideId);
      expect(finalRide.availableSeats, equals(0), reason: 'Seats must reach exactly 0, never negative');
    });
  });
}
