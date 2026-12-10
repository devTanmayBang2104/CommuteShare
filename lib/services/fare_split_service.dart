import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../utils/platform_storage.dart';
import '../models/safety_models.dart';
import '../models/booking_model.dart';
import '../models/ride_model.dart';
import '../utils/osm_coordinates.dart';

class FareSplitService {
  static final FareSplitService instance = FareSplitService._internal();

  final List<FareSplitModel> _splits = [];

  FareSplitService() {
    _loadFromStorage();
  }

  FareSplitService._internal() {
    _loadFromStorage();
  }

  List<FareSplitModel> get splits => List.unmodifiable(_splits);

  void _loadFromStorage() {
    if (kIsWeb) {
      try {
        final raw = PlatformStorage.getItem('cs_fare_splits');
        if (raw != null && raw.isNotEmpty) {
          final List<dynamic> decoded = jsonDecode(raw);
          _splits.clear();
          for (final item in decoded) {
            _splits.add(FareSplitModel.fromMap(Map<String, dynamic>.from(item)));
          }
        }
      } catch (e) {
        debugPrint('Error loading fare splits: $e');
      }
    }
  }

  void _persistToStorage() {
    if (kIsWeb) {
      try {
        PlatformStorage.setItem('cs_fare_splits',
            jsonEncode(_splits.map((s) => s.toMap()).toList()));
      } catch (e) {
        debugPrint('Error saving fare splits: $e');
      }
    }
  }

  /// Calculate smart fare with distance-based pricing, peak hour surge, and seat multiplier
  static FareBreakdown calculateSmartFare({
    required RideModel ride,
    required int seatsRequested,
  }) {
    // Base rate per km
    const double baseRatePerKm = 2.5; // ₹2.50 per km base
    const double minimumFare = 50.0;

    // Calculate distance
    double distanceKm = 0;
    if (ride.pickupLat != null && ride.pickupLon != null &&
        ride.dropLat != null && ride.dropLon != null) {
      distanceKm = OsmGeoService.calculateDistanceKm(
        ride.pickupLat!, ride.pickupLon!,
        ride.dropLat!, ride.dropLon!,
      );
    } else {
      // Estimate from city coordinates
      final pickup = OsmGeoService.resolveLocation(ride.originCity, ride.pickupPoint, null, null);
      final drop = OsmGeoService.resolveLocation(ride.destinationCity, ride.dropPoint, null, null);
      distanceKm = OsmGeoService.calculateDistanceKm(pickup.lat, pickup.lon, drop.lat, drop.lon);
    }

    // Distance surcharge (longer trips get slight discount per km)
    double distanceFare = distanceKm * baseRatePerKm;
    if (distanceKm > 100) {
      distanceFare = 100 * baseRatePerKm + (distanceKm - 100) * (baseRatePerKm * 0.8);
    }

    // Peak hour multiplier (7-10 AM, 5-8 PM on weekdays)
    double peakMultiplier = 1.0;
    final hour = ride.departureTime.hour;
    final isWeekday = ride.departureTime.weekday <= 5;
    if (isWeekday) {
      if ((hour >= 7 && hour <= 9) || (hour >= 17 && hour <= 19)) {
        peakMultiplier = 1.25; // 25% surge during peak hours
      } else if (hour >= 22 || hour <= 5) {
        peakMultiplier = 1.15; // 15% late-night surcharge
      }
    }

    // Calculate per-seat fare
    final totalRideCost = math.max(minimumFare, distanceFare * peakMultiplier);
    final perSeatFare = totalRideCost / ride.totalSeats;
    final passengerTotal = perSeatFare * seatsRequested;

    // CO2 savings calculation (average car emits 120g CO2/km)
    final co2SavedGrams = distanceKm * 120 * (ride.totalSeats - 1) / ride.totalSeats;

    return FareBreakdown(
      distanceKm: distanceKm,
      baseFare: distanceFare / ride.totalSeats * seatsRequested,
      distanceSurcharge: distanceKm > 100 ? (distanceKm - 100) * baseRatePerKm * 0.2 : 0,
      peakHourMultiplier: peakMultiplier,
      perSeatFare: perSeatFare,
      totalFare: passengerTotal,
      seatsBooked: seatsRequested,
      co2SavedGrams: co2SavedGrams,
      moneySavedVsSolo: totalRideCost - passengerTotal,
      driverSetPrice: ride.pricePerSeat * seatsRequested,
    );
  }

  FareSplitModel createFareSplit({
    required String rideId,
    required BookingModel booking,
    required FareBreakdown breakdown,
  }) {
    final split = FareSplitModel(
      splitId: 'fs_${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(999)}',
      rideId: rideId,
      payerId: booking.passengerId,
      payerName: booking.passengerName,
      receiverId: booking.driverId,
      receiverName: booking.driverName,
      amount: breakdown.driverSetPrice, // Use driver's set price as actual payment
      baseFare: breakdown.baseFare,
      distanceSurcharge: breakdown.distanceSurcharge,
      peakHourMultiplier: breakdown.peakHourMultiplier,
      seatsBooked: breakdown.seatsBooked,
      createdAt: DateTime.now(),
    );

    _splits.add(split);
    _persistToStorage();
    return split;
  }

  Future<void> settleFareSplit(String splitId) async {
    final idx = _splits.indexWhere((s) => s.splitId == splitId);
    if (idx != -1) {
      _splits[idx] = _splits[idx].copyWith(
        status: 'settled',
        settledAt: DateTime.now(),
      );
      _persistToStorage();
    }
  }

  List<FareSplitModel> getSplitsForUser(String userId) {
    return _splits.where((s) => s.payerId == userId || s.receiverId == userId).toList();
  }

  List<FareSplitModel> getSplitsForRide(String rideId) {
    return _splits.where((s) => s.rideId == rideId).toList();
  }

  /// Get payment ledger summary for a user
  PaymentLedger getLedgerForUser(String userId) {
    final userSplits = getSplitsForUser(userId);
    double totalOwed = 0;
    double totalOwing = 0;
    double totalSettled = 0;
    int pendingCount = 0;

    for (final split in userSplits) {
      if (split.payerId == userId) {
        // User owes this amount
        if (split.status == 'pending') {
          totalOwed += split.amount;
          pendingCount++;
        } else {
          totalSettled += split.amount;
        }
      } else {
        // User is owed this amount
        if (split.status == 'pending') {
          totalOwing += split.amount;
          pendingCount++;
        } else {
          totalSettled += split.amount;
        }
      }
    }

    return PaymentLedger(
      totalOwed: totalOwed,
      totalOwing: totalOwing,
      totalSettled: totalSettled,
      pendingCount: pendingCount,
      splits: userSplits,
    );
  }
}

class FareBreakdown {
  final double distanceKm;
  final double baseFare;
  final double distanceSurcharge;
  final double peakHourMultiplier;
  final double perSeatFare;
  final double totalFare;
  final int seatsBooked;
  final double co2SavedGrams;
  final double moneySavedVsSolo;
  final double driverSetPrice;

  const FareBreakdown({
    required this.distanceKm,
    required this.baseFare,
    required this.distanceSurcharge,
    required this.peakHourMultiplier,
    required this.perSeatFare,
    required this.totalFare,
    required this.seatsBooked,
    required this.co2SavedGrams,
    required this.moneySavedVsSolo,
    required this.driverSetPrice,
  });
}

class PaymentLedger {
  final double totalOwed;
  final double totalOwing;
  final double totalSettled;
  final int pendingCount;
  final List<FareSplitModel> splits;

  const PaymentLedger({
    required this.totalOwed,
    required this.totalOwing,
    required this.totalSettled,
    required this.pendingCount,
    required this.splits,
  });

  double get netBalance => totalOwing - totalOwed;
}
