import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/models/telemetry_models.dart';
import 'package:commute_share/models/verification_models.dart';
import 'package:commute_share/models/ride_preferences_models.dart';
import 'package:commute_share/models/ride_model.dart';
import 'package:commute_share/services/telemetry_service.dart';
import 'package:commute_share/services/trust_verification_service.dart';
import 'package:commute_share/services/dynamic_pricing_service.dart';
import 'package:commute_share/services/recurring_commute_service.dart';
import 'package:commute_share/services/ride_preferences_service.dart';

void main() {
  group('1. Feature 1: Live Geofence Telemetry & Deviation Detection Engine', () {
    test('TripTelemetryModel serialization and deserialization integrity', () {
      final now = DateTime.now();
      final telem = TripTelemetryModel(
        telemetryId: 'tel_101',
        rideId: 'ride_mum_pun_01',
        driverId: 'drv_001',
        currentLatitude: 18.8350,
        currentLongitude: 73.2850,
        speedKmH: 85.0,
        heading: 120.0,
        currentMilestone: 'Khalapur Toll Plaza',
        etaMinutesRemaining: 50,
        distanceCoveredKm: 65.0,
        distanceRemainingKm: 85.0,
        timestamp: now,
      );

      final map = telem.toMap();
      expect(map['telemetryId'], 'tel_101');
      expect(map['rideId'], 'ride_mum_pun_01');
      expect(map['currentMilestone'], 'Khalapur Toll Plaza');
      expect(map['speedKmH'], 85.0);

      final restored = TripTelemetryModel.fromMap(map);
      expect(restored.telemetryId, telem.telemetryId);
      expect(restored.rideId, telem.rideId);
      expect(restored.currentMilestone, telem.currentMilestone);
      expect(restored.distanceCoveredKm, 65.0);
    });

    test('GeofenceAlertModel serialization and acknowledgement copyWith', () {
      final alert = GeofenceAlertModel(
        alertId: 'al_01',
        rideId: 'ride_01',
        alertType: 'corridor_deviation',
        severity: 'warning',
        deviationDistanceKm: 4.2,
        description: 'Deviated 4.2km from Mumbai-Pune corridor',
        detectedAt: DateTime.now(),
        isAcknowledged: false,
      );

      expect(alert.isAcknowledged, false);
      final ack = alert.copyWith(isAcknowledged: true);
      expect(ack.isAcknowledged, true);
      expect(ack.deviationDistanceKm, 4.2);

      final map = ack.toMap();
      expect(map['isAcknowledged'], true);
      final restored = GeofenceAlertModel.fromMap(map);
      expect(restored.alertId, 'al_01');
    });

    test('TelemetryService calculates Haversine distance and detects corridor deviations', () {
      final service = TelemetryService();
      service.clearAlerts();

      // Test distance between Dadar (19.0176, 72.8468) and Vashi (19.0626, 72.9978) ~ 16.6 km
      final dist = service.calculateDistanceKm(19.0176, 72.8468, 19.0626, 72.9978);
      expect(dist, greaterThan(15.0));
      expect(dist, lessThan(20.0));

      // On-corridor ping at Khalapur Toll
      final onRoute = service.recordTelemetry(
        rideId: 'ride_test_telemetry',
        driverId: 'drv_1',
        latitude: 18.8350,
        longitude: 73.2850,
        speedKmH: 80.0,
        heading: 120.0,
      );
      expect(onRoute.currentMilestone, 'Khalapur Toll Plaza');
      expect(onRoute.etaMinutesRemaining, greaterThan(0));

      // Off-corridor ping (Alibaug detour ~ 35km off route)
      service.recordTelemetry(
        rideId: 'ride_test_telemetry',
        driverId: 'drv_1',
        latitude: 18.6500,
        longitude: 72.8700,
        speedKmH: 60.0,
        heading: 180.0,
      );

      expect(service.allAlerts.any((a) => a.alertType == 'corridor_deviation'), true);

      // Overspeeding ping (> 110 km/h)
      service.recordTelemetry(
        rideId: 'ride_test_telemetry',
        driverId: 'drv_1',
        latitude: 18.7020,
        longitude: 73.6620,
        speedKmH: 125.0,
        heading: 120.0,
      );

      expect(service.allAlerts.any((a) => a.alertType == 'overspeeding'), true);
    });
  });

  group('2. Feature 2: Driver KYC & Trust Score Compliance Subsystem', () {
    test('TrustVerificationService validates Indian DL, RC and Aadhaar formats', () {
      final service = TrustVerificationService();

      expect(service.validateDlFormat('MH1420190012345'), true);
      expect(service.validateDlFormat('DL-1420110012345'), true);
      expect(service.validateDlFormat('INVALID_DL'), false);

      expect(service.validateRcFormat('MH12RN4420'), true);
      expect(service.validateRcFormat('MH-12-AB-1234'), true);
      expect(service.validateRcFormat('ABC'), false);

      expect(service.validateAadhaarFormat('982188441122'), true);
      expect(service.validateAadhaarFormat('XXXX-XXXX-1122'), true);
      expect(service.validateAadhaarFormat('123'), false);
    });

    test('TrustVerificationService calculates weighted trust score and tier badge', () async {
      final service = TrustVerificationService();

      final verified = await service.submitVerification(
        driverId: 'drv_full_tier',
        driverName: 'Tanmay Bange',
        dlNumber: 'MH1420190089211',
        dlExpiry: DateTime.now().add(const Duration(days: 700)),
        aadhaarNumber: '982188441122',
        rcNumber: 'MH12RN4420',
        vehicleModel: 'Tata Nexon EV Max',
        insurancePolicy: 'BAJAJ-ALLIANZ-889921',
        insuranceExpiry: DateTime.now().add(const Duration(days: 300)),
        tripsCount: 48,
        rating: 4.95,
      );

      expect(verified.dlVerified, true);
      expect(verified.rcVerified, true);
      expect(verified.insuranceVerified, true);
      expect(verified.aadhaarVerified, true);
      expect(verified.backgroundCheckStatus, 'cleared');
      expect(verified.trustScore, greaterThanOrEqualTo(90));
      expect(verified.verificationBadge, 'platinum');
    });

    test('TrustVerificationService yields unverified tier for invalid/expired docs', () {
      final service = TrustVerificationService();

      final unverified = DriverCredentialsModel(
        driverId: 'drv_unv',
        driverName: 'New Driver',
        drivingLicenseNumber: 'INVALID',
        dlVerified: false,
        aadhaarMasked: 'XXXX-XXXX-0000',
        aadhaarVerified: false,
        rcNumber: 'BAD_RC',
        vehicleModel: 'Sedan',
        rcVerified: false,
        insurancePolicyNumber: 'NONE',
        insuranceVerified: false,
      );

      final scored = service.computeTrustScore(unverified);
      expect(scored.trustScore, lessThan(50));
      expect(scored.verificationBadge, 'unverified');
    });

    test('UIDAI Aadhaar Privacy: Driver national identity is vault-encrypted and never reveals raw digits', () {
      final creds = DriverCredentialsModel(
        driverId: 'drv_pvt',
        driverName: 'Verified Driver',
        drivingLicenseNumber: 'MH1420190012345',
        aadhaarMasked: '●●●● Verified & Vault Encrypted',
        aadhaarVerified: true,
        rcNumber: 'MH12RN4420',
        vehicleModel: 'EV Max',
        insurancePolicyNumber: 'POL-12345',
      );

      // Verify privacy-safe display never contains any digits
      expect(creds.aadhaarPrivacySafeDisplay, contains('Verified & Vault Encrypted'));
      expect(RegExp(r'\d{4}').hasMatch(creds.aadhaarPrivacySafeDisplay), false);
      expect(RegExp(r'\d{12}').hasMatch(creds.aadhaarMasked), false);
    });
  });

  group('3. Feature 3: Dynamic Surge & Toll-Sharing Fuel Optimization Engine', () {
    test('DynamicPricingService calculates surge multiplier for peak hours and weather', () {
      final service = DynamicPricingService();

      // Normal Tuesday noon
      final normalTime = DateTime(2026, 11, 24, 13, 0);
      final normalSurge = service.calculateSurgeMultiplier(departureTime: normalTime);
      expect(normalSurge['multiplier'], 1.0);

      // Friday evening weekend rush (18:30)
      final peakTime = DateTime(2026, 11, 27, 18, 30);
      final peakSurge = service.calculateSurgeMultiplier(departureTime: peakTime);
      expect((peakSurge['multiplier'] as num), greaterThan(1.0));

      // Monsoon surcharge
      final rainSurge = service.calculateSurgeMultiplier(departureTime: normalTime, isRaining: true);
      expect((rainSurge['multiplier'] as num), greaterThan(1.0));
      expect((rainSurge['reason'] as String).contains('Monsoon'), true);
    });

    test('DynamicPricingService calculates Fuel and FASTag Toll split', () {
      final service = DynamicPricingService();

      // EV Fuel Optimization for 150 km trip with 3 passengers
      final evOpt = service.calculateFuelOptimization(
        vehicleType: 'electric',
        tripDistanceKm: 150.0,
        passengerCount: 3,
      );
      expect(evOpt.vehicleType, 'electric');
      expect(evOpt.totalFuelExpenseInr, greaterThan(0));
      expect(evOpt.co2SavedVsSingleOccupancyKg, greaterThan(0));

      // Toll Split for Mumbai-Pune corridor (₹320 toll)
      final toll = service.calculateTollSplit(
        origin: 'Mumbai',
        destination: 'Pune',
        passengerCount: 3,
      );
      expect(toll.totalTollFeeInr, 320.0);
      expect(toll.tollContributionPerSeatInr, 80.0); // 320 / (3 + 1 occupants) = 80
      expect(toll.tollPlazaNames.length, 2);
    });

    test('DynamicPricingService generates comprehensive fair dynamic quote', () {
      final service = DynamicPricingService();
      final quote = service.generateQuote(
        baseFare: 300.0,
        origin: 'Mumbai',
        destination: 'Pune',
        departureTime: DateTime(2026, 11, 27, 18, 30),
        vehicleType: 'electric',
        passengerCount: 3,
      );

      expect(quote.totalFarePerSeat, greaterThan(300.0));
      expect(quote.tollCostPerSeat, 80.0);
      expect(quote.fuelOptimization.efficiencyKmPerUnit, 7.0);
      expect(quote.tollSplit.corridorName, contains('Mumbai'));
    });
  });

  group('4. Feature 4: Recurring Commuter Pass & Scheduled Carpool Pools', () {
    test('RecurringCommuteService calculates pass discounts and handles subscriptions', () {
      final service = RecurringCommuteService();
      service.initializeMockPools();

      final weekly = service.calculatePassPricing(passType: 'weekly', baseFarePerTrip: 250.0);
      expect(weekly['tripsCount'], 10);
      expect(weekly['discountPercent'], 15.0);

      final monthly = service.calculatePassPricing(passType: 'monthly', baseFarePerTrip: 250.0);
      expect(monthly['tripsCount'], 22);
      expect(monthly['discountPercent'], 25.0);

      final quarterly = service.calculatePassPricing(passType: 'quarterly', baseFarePerTrip: 250.0);
      expect(quarterly['tripsCount'], 66);
      expect(quarterly['discountPercent'], 35.0);
    });

    test('RecurringCommuteService purchase, ride check-in and blackout date extension', () {
      final service = RecurringCommuteService();

      final pass = service.purchasePass(
        userId: 'test_commuter_01',
        userName: 'Tanmay Bange',
        origin: 'Thane',
        destination: 'Hinjewadi',
        preferredTime: '07:30 AM',
        passType: 'weekly',
        baseFarePerTrip: 200.0,
      );

      expect(pass.remainingRides, 10);
      expect(pass.status, 'active');

      // Check-in 1 ride
      final afterCheckIn = service.checkInTrip(pass.passId);
      expect(afterCheckIn?.ridesCompleted, 1);
      expect(afterCheckIn?.remainingRides, 9);

      // Add blackout leave date
      final initialValidUntil = pass.validUntil;
      final afterBlackout = service.addBlackoutDate(pass.passId, '2026-12-01');
      expect(afterBlackout?.blackoutDates.contains('2026-12-01'), true);
      expect(afterBlackout?.validUntil.isAfter(initialValidUntil), true);
    });
  });

  group('5. Feature 5: Smart Ride Preferences & Women-Only Pink Pool Subsystem', () {
    test('RidePreferencesModel serialization, copyWith, and validation', () {
      const prefs = RidePreferencesModel(
        preferenceId: 'pref_test_01',
        rideId: 'ride_100',
        isLadiesOnly: true,
        luggageCapacity: 'heavy',
        isQuietRide: true,
        allowsPets: false,
        acSetting: 'full_ac',
        permitsSmoking: false,
        customGuidelines: 'Pink Pool Carpool',
      );

      final map = prefs.toMap();
      expect(map['preferenceId'], 'pref_test_01');
      expect(map['isLadiesOnly'], true);
      expect(map['luggageCapacity'], 'heavy');
      expect(map['isQuietRide'], true);
      expect(map['acSetting'], 'full_ac');

      final reconstructed = RidePreferencesModel.fromMap(map);
      expect(reconstructed.preferenceId, prefs.preferenceId);
      expect(reconstructed.isLadiesOnly, true);
      expect(reconstructed.luggageCapacity, 'heavy');

      final toggled = prefs.copyWith(allowsPets: true, acSetting: 'natural_air');
      expect(toggled.allowsPets, true);
      expect(toggled.acSetting, 'natural_air');
    });

    test('RidePreferencesService filters rides accurately by Pink Pool and comfort criteria', () {
      final service = RidePreferencesService();
      service.initializeDefaults();

      final r1 = RideModel(
        rideId: 'ride_mumbai_pune_1',
        driverId: 'drv_1',
        driverName: 'Tanmay Bange',
        driverPhone: '9876543210',
        carModel: 'Tata Nexon EV Max',
        originCity: 'Mumbai',
        pickupPoint: 'Dadar',
        destinationCity: 'Pune',
        dropPoint: 'Wakad',
        departureTime: DateTime.now(),
        availableSeats: 3,
        totalSeats: 4,
        pricePerSeat: 250.0,
        createdAt: DateTime.now(),
      );

      final rPink = RideModel(
        rideId: 'ride_pune_mumbai_pink',
        driverId: 'drv_female_1',
        driverName: 'Priya Sharma',
        driverPhone: '9876543211',
        carModel: 'Hyundai i20',
        originCity: 'Pune',
        pickupPoint: 'Wakad',
        destinationCity: 'Mumbai',
        dropPoint: 'Dadar',
        departureTime: DateTime.now(),
        availableSeats: 3,
        totalSeats: 4,
        pricePerSeat: 280.0,
        createdAt: DateTime.now(),
      );

      final rLatur = RideModel(
        rideId: 'ride_pune_latur_1',
        driverId: 'drv_2',
        driverName: 'Vikram',
        driverPhone: '9876543212',
        carModel: 'Honda City',
        originCity: 'Pune',
        pickupPoint: 'Swargate',
        destinationCity: 'Latur',
        dropPoint: 'Shivaji Chowk',
        departureTime: DateTime.now(),
        availableSeats: 2,
        totalSeats: 4,
        pricePerSeat: 450.0,
        createdAt: DateTime.now(),
      );

      final List<RideModel> all = [r1, rPink, rLatur];

      // 1. Filter by Women-Only Pink Pool
      final pinkOnly = service.filterRidesByPreferences(allRides: all, requireLadiesOnly: true);
      expect(pinkOnly.length, 1);
      expect(pinkOnly.first.rideId, 'ride_pune_mumbai_pink');

      // 2. Filter by Pet Friendly
      final petFriendly = service.filterRidesByPreferences(allRides: all, requirePetFriendly: true);
      expect(petFriendly.any((r) => r.rideId == 'ride_pune_mumbai_pink'), true);

      // 3. Filter by Heavy Luggage capacity
      final heavyLuggage = service.filterRidesByPreferences(allRides: all, minLuggageCapacity: 'heavy');
      expect(heavyLuggage.length, 1);
      expect(heavyLuggage.first.rideId, 'ride_pune_latur_1');
    });
  });
}
