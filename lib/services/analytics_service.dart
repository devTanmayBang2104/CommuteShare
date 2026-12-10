import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../utils/platform_storage.dart';
import '../models/ride_model.dart';
import '../models/booking_model.dart';
import '../utils/osm_coordinates.dart';

class AnalyticsService {
  AnalyticsService();

  /// CO2 emission factor: average car emits ~120g CO2 per km
  static const double _co2GramsPerKm = 120.0;

  /// Average fuel cost per km in INR
  static const double _fuelCostPerKm = 8.5;

  /// Calculate distance for a ride
  static double getRideDistanceKm(RideModel ride) {
    if (ride.pickupLat != null && ride.pickupLon != null &&
        ride.dropLat != null && ride.dropLon != null) {
      return OsmGeoService.calculateDistanceKm(
        ride.pickupLat!, ride.pickupLon!,
        ride.dropLat!, ride.dropLon!,
      );
    }
    final pickup = OsmGeoService.resolveLocation(ride.originCity, ride.pickupPoint, null, null);
    final drop = OsmGeoService.resolveLocation(ride.destinationCity, ride.dropPoint, null, null);
    return OsmGeoService.calculateDistanceKm(pickup.lat, pickup.lon, drop.lat, drop.lon);
  }

  /// Calculate comprehensive analytics for a user's ride history
  static RideAnalytics calculateAnalytics({
    required List<RideModel> rides,
    required List<BookingModel> bookings,
    required String userId,
    required bool isDriver,
  }) {
    double totalDistanceKm = 0;
    double totalCo2SavedKg = 0;
    double totalMoneySaved = 0;
    double totalEarnings = 0;
    int completedTrips = 0;
    int activeTrips = 0;
    final Map<String, int> routeFrequency = {};
    final Map<String, double> monthlyDistance = {};
    final Map<String, double> monthlyEarnings = {};
    final Map<String, int> monthlyTrips = {};
    int totalPassengersServed = 0;

    if (isDriver) {
      final driverRides = rides.where((r) => r.driverId == userId || r.driverName.isNotEmpty).toList();
      for (final ride in driverRides) {
        final dist = getRideDistanceKm(ride);
        final monthKey = '${ride.departureTime.year}-${ride.departureTime.month.toString().padLeft(2, '0')}';

        if (ride.status == 'completed') {
          completedTrips++;
          totalDistanceKm += dist;

          // CO2 saved = distance * emission_factor * (passengers_in_car / total_if_each_drove_separately)
          final passengersServed = ride.totalSeats - ride.availableSeats;
          totalPassengersServed += passengersServed;
          if (passengersServed > 0) {
            totalCo2SavedKg += (dist * _co2GramsPerKm * passengersServed / (passengersServed + 1)) / 1000;
          }

          // Earnings
          final earnings = ride.pricePerSeat * passengersServed;
          totalEarnings += earnings;
          monthlyEarnings[monthKey] = (monthlyEarnings[monthKey] ?? 0) + earnings;

          // Money saved (fuel cost offset by shared ride)
          totalMoneySaved += dist * _fuelCostPerKm * passengersServed / (passengersServed + 1);

          monthlyDistance[monthKey] = (monthlyDistance[monthKey] ?? 0) + dist;
          monthlyTrips[monthKey] = (monthlyTrips[monthKey] ?? 0) + 1;
        } else if (ride.status == 'scheduled' || ride.status == 'ongoing') {
          activeTrips++;
        }

        final route = '${ride.originCity} → ${ride.destinationCity}';
        routeFrequency[route] = (routeFrequency[route] ?? 0) + 1;
      }
    } else {
      final passengerBookings = bookings.where((b) => b.passengerId == userId).toList();
      for (final booking in passengerBookings) {
        // Find matching ride
        final matchingRide = rides.where((r) => r.rideId == booking.rideId).firstOrNull;
        final dist = matchingRide != null ? getRideDistanceKm(matchingRide) : _estimateDistance(booking);
        final monthKey = '${booking.departureTime.year}-${booking.departureTime.month.toString().padLeft(2, '0')}';

        if (booking.status == 'completed') {
          completedTrips++;
          totalDistanceKm += dist;

          // CO2 saved vs driving alone
          totalCo2SavedKg += (dist * _co2GramsPerKm * 0.75) / 1000; // ~75% reduction by sharing

          // Money saved = fuel cost of solo driving - carpool fare paid
          final soloFuelCost = dist * _fuelCostPerKm;
          totalMoneySaved += math.max(0, soloFuelCost - booking.totalPrice);

          monthlyDistance[monthKey] = (monthlyDistance[monthKey] ?? 0) + dist;
          monthlyTrips[monthKey] = (monthlyTrips[monthKey] ?? 0) + 1;
        } else if (booking.status == 'confirmed' || booking.status == 'in_progress') {
          activeTrips++;
        }

        final route = '${booking.originCity} → ${booking.destinationCity}';
        routeFrequency[route] = (routeFrequency[route] ?? 0) + 1;
      }
    }

    // Sort route frequency
    final sortedRoutes = routeFrequency.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topRoutes = sortedRoutes.take(5).map((e) => MapEntry(e.key, e.value)).toList();

    // Trees equivalent (1 tree absorbs ~22 kg CO2 per year)
    final treesEquivalent = totalCo2SavedKg / 22.0;

    return RideAnalytics(
      totalDistanceKm: totalDistanceKm,
      totalCo2SavedKg: totalCo2SavedKg,
      totalMoneySaved: totalMoneySaved,
      totalEarnings: totalEarnings,
      completedTrips: completedTrips,
      activeTrips: activeTrips,
      totalPassengersServed: totalPassengersServed,
      treesEquivalent: treesEquivalent,
      topRoutes: topRoutes,
      monthlyDistance: monthlyDistance,
      monthlyEarnings: monthlyEarnings,
      monthlyTrips: monthlyTrips,
    );
  }

  static double _estimateDistance(BookingModel booking) {
    final pickup = OsmGeoService.resolveLocation(booking.originCity, null, null, null);
    final drop = OsmGeoService.resolveLocation(booking.destinationCity, null, null, null);
    return OsmGeoService.calculateDistanceKm(pickup.lat, pickup.lon, drop.lat, drop.lon);
  }

  /// Save analytics snapshot for trending
  static void persistAnalyticsSnapshot(String userId, RideAnalytics analytics) {
    if (kIsWeb) {
      try {
        PlatformStorage.setItem('cs_analytics_$userId', jsonEncode({
          'totalDistanceKm': analytics.totalDistanceKm,
          'totalCo2SavedKg': analytics.totalCo2SavedKg,
          'totalMoneySaved': analytics.totalMoneySaved,
          'totalEarnings': analytics.totalEarnings,
          'completedTrips': analytics.completedTrips,
          'treesEquivalent': analytics.treesEquivalent,
          'snapshotAt': DateTime.now().toIso8601String(),
        }));
      } catch (_) {}
    }
  }
}

class RideAnalytics {
  final double totalDistanceKm;
  final double totalCo2SavedKg;
  final double totalMoneySaved;
  final double totalEarnings;
  final int completedTrips;
  final int activeTrips;
  final int totalPassengersServed;
  final double treesEquivalent;
  final List<MapEntry<String, int>> topRoutes;
  final Map<String, double> monthlyDistance;
  final Map<String, double> monthlyEarnings;
  final Map<String, int> monthlyTrips;

  const RideAnalytics({
    required this.totalDistanceKm,
    required this.totalCo2SavedKg,
    required this.totalMoneySaved,
    required this.totalEarnings,
    required this.completedTrips,
    required this.activeTrips,
    required this.totalPassengersServed,
    required this.treesEquivalent,
    required this.topRoutes,
    required this.monthlyDistance,
    required this.monthlyEarnings,
    required this.monthlyTrips,
  });
}
