import 'dart:math' as math;
import '../models/ride_model.dart';
import '../models/booking_model.dart';
import '../utils/osm_coordinates.dart';

class RouteMatchingService {
  /// Maximum distance in km between two points to consider them "nearby"
  static const double _proximityThresholdKm = 15.0;

  /// Minimum overlap percentage to recommend a ride
  static const double minOverlapPercent = 30.0;

  /// Find recommended rides for a passenger based on their booking history
  static List<RideRecommendation> getRecommendations({
    required List<RideModel> availableRides,
    required List<BookingModel> userBookings,
    required String userId,
    int maxResults = 5,
  }) {
    if (userBookings.isEmpty && availableRides.isNotEmpty) {
      // No history → recommend popular corridors
      return _getPopularCorridorRecommendations(availableRides, userId, maxResults);
    }

    // Extract user's frequent origins and destinations
    final userOrigins = <OsmLocation>[];
    final userDestinations = <OsmLocation>[];
    final routePatterns = <String, int>{};

    for (final booking in userBookings) {
      final origin = OsmGeoService.resolveLocation(booking.originCity, null, null, null);
      final dest = OsmGeoService.resolveLocation(booking.destinationCity, null, null, null);
      userOrigins.add(origin);
      userDestinations.add(dest);

      final pattern = '${booking.originCity}→${booking.destinationCity}';
      routePatterns[pattern] = (routePatterns[pattern] ?? 0) + 1;
    }

    // Detect recurring patterns
    final recurringRoutes = routePatterns.entries
        .where((e) => e.value >= 2)
        .map((e) => e.key)
        .toSet();

    final recommendations = <RideRecommendation>[];

    for (final ride in availableRides) {
      if (ride.driverId == userId) continue; // Skip own rides
      if (ride.availableSeats <= 0) continue;

      final rideOrigin = OsmGeoService.resolveLocation(
        ride.originCity, ride.pickupPoint, ride.pickupLat, ride.pickupLon,
      );
      final rideDest = OsmGeoService.resolveLocation(
        ride.destinationCity, ride.dropPoint, ride.dropLat, ride.dropLon,
      );

      double bestOriginProximity = double.infinity;
      double bestDestProximity = double.infinity;

      // Check proximity to user's frequent locations
      for (final uOrigin in userOrigins) {
        final dist = OsmGeoService.calculateDistanceKm(
          uOrigin.lat, uOrigin.lon, rideOrigin.lat, rideOrigin.lon,
        );
        if (dist < bestOriginProximity) bestOriginProximity = dist;
      }

      for (final uDest in userDestinations) {
        final dist = OsmGeoService.calculateDistanceKm(
          uDest.lat, uDest.lon, rideDest.lat, rideDest.lon,
        );
        if (dist < bestDestProximity) bestDestProximity = dist;
      }

      // Calculate route overlap score
      final overlapPercent = _calculateRouteOverlap(
        rideOrigin, rideDest, userOrigins, userDestinations,
      );

      // Check if it matches a recurring pattern
      final routeKey = '${ride.originCity}→${ride.destinationCity}';
      final isRecurring = recurringRoutes.contains(routeKey);

      // Calculate composite relevance score (0-100)
      double relevanceScore = 0;

      // Origin proximity score (max 30 points)
      if (bestOriginProximity < _proximityThresholdKm) {
        relevanceScore += 30 * (1 - bestOriginProximity / _proximityThresholdKm);
      }

      // Destination proximity score (max 30 points)
      if (bestDestProximity < _proximityThresholdKm) {
        relevanceScore += 30 * (1 - bestDestProximity / _proximityThresholdKm);
      }

      // Route overlap bonus (max 25 points)
      relevanceScore += math.min(25, overlapPercent * 0.25);

      // Recurring pattern bonus (15 points)
      if (isRecurring) relevanceScore += 15;

      // Time proximity bonus (rides departing within preferred hours)
      final preferredHours = _extractPreferredHours(userBookings);
      final hourDiff = (ride.departureTime.hour - preferredHours).abs();
      if (hourDiff <= 2) {
        relevanceScore += 10 * (1 - hourDiff / 2);
      }

      // Price attractiveness bonus
      if (ride.pricePerSeat > 0) {
        relevanceScore += math.min(5, 500 / ride.pricePerSeat);
      }

      if (relevanceScore >= 15) { // Minimum threshold
        String reason;
        if (isRecurring) {
          reason = 'Matches your frequent ${ride.originCity} → ${ride.destinationCity} route';
        } else if (bestOriginProximity < 5 && bestDestProximity < 5) {
          reason = 'Near your usual pickup & drop locations';
        } else if (overlapPercent > 50) {
          reason = '${overlapPercent.round()}% route overlap with your trips';
        } else if (bestOriginProximity < _proximityThresholdKm) {
          reason = 'Pickup near your usual area (${bestOriginProximity.toStringAsFixed(1)} km)';
        } else {
          reason = 'Similar corridor to your past rides';
        }

        recommendations.add(RideRecommendation(
          ride: ride,
          relevanceScore: math.min(100, relevanceScore),
          reason: reason,
          originProximityKm: bestOriginProximity,
          destProximityKm: bestDestProximity,
          routeOverlapPercent: overlapPercent,
          isRecurringRoute: isRecurring,
        ));
      }
    }

    recommendations.sort((a, b) => b.relevanceScore.compareTo(a.relevanceScore));
    return recommendations.take(maxResults).toList();
  }

  static double _calculateRouteOverlap(
    OsmLocation rideOrigin,
    OsmLocation rideDest,
    List<OsmLocation> userOrigins,
    List<OsmLocation> userDests,
  ) {
    if (userOrigins.isEmpty) return 0;

    double maxOverlap = 0;
    for (int i = 0; i < userOrigins.length; i++) {
      final uOrigin = userOrigins[i];
      final uDest = i < userDests.length ? userDests[i] : userOrigins[0];

      // Calculate bearing alignment
      final rideBearing = _calculateBearing(rideOrigin, rideDest);
      final userBearing = _calculateBearing(uOrigin, uDest);
      final bearingDiff = (rideBearing - userBearing).abs();
      final normalizedBearingDiff = bearingDiff > 180 ? 360 - bearingDiff : bearingDiff;

      // High overlap if bearings are within 30 degrees
      if (normalizedBearingDiff < 45) {
        final overlap = 100 * (1 - normalizedBearingDiff / 45);
        if (overlap > maxOverlap) maxOverlap = overlap;
      }
    }
    return maxOverlap;
  }

  static double _calculateBearing(OsmLocation from, OsmLocation to) {
    final dLon = (to.lon - from.lon) * math.pi / 180;
    final lat1 = from.lat * math.pi / 180;
    final lat2 = to.lat * math.pi / 180;

    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);

    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  static int _extractPreferredHours(List<BookingModel> bookings) {
    if (bookings.isEmpty) return 9; // Default to 9 AM
    final hours = bookings.map((b) => b.departureTime.hour).toList();
    final sum = hours.fold<int>(0, (prev, h) => prev + h);
    return sum ~/ hours.length;
  }

  static List<RideRecommendation> _getPopularCorridorRecommendations(
    List<RideModel> rides, String userId, int maxResults,
  ) {
    // For users with no history, recommend rides on popular corridors
    final corridorCount = <String, int>{};
    for (final ride in rides) {
      final key = '${ride.originCity}→${ride.destinationCity}';
      corridorCount[key] = (corridorCount[key] ?? 0) + 1;
    }

    final recommendations = <RideRecommendation>[];
    for (final ride in rides) {
      if (ride.driverId == userId) continue;
      if (ride.availableSeats <= 0) continue;

      final key = '${ride.originCity}→${ride.destinationCity}';
      final popularity = corridorCount[key] ?? 1;

      recommendations.add(RideRecommendation(
        ride: ride,
        relevanceScore: math.min(100, popularity * 20.0),
        reason: 'Popular route with $popularity available ride${popularity > 1 ? 's' : ''}',
        originProximityKm: 0,
        destProximityKm: 0,
        routeOverlapPercent: 0,
        isRecurringRoute: false,
      ));
    }

    recommendations.sort((a, b) => b.relevanceScore.compareTo(a.relevanceScore));
    return recommendations.take(maxResults).toList();
  }

  /// Detect recurring ride patterns from booking history
  static List<RecurringPattern> detectRecurringPatterns(List<BookingModel> bookings) {
    final patterns = <String, List<BookingModel>>{};
    for (final b in bookings) {
      final key = '${b.originCity}→${b.destinationCity}';
      patterns.putIfAbsent(key, () => []).add(b);
    }

    return patterns.entries
        .where((e) => e.value.length >= 2)
        .map((e) {
          final bookingList = e.value..sort((a, b) => a.departureTime.compareTo(b.departureTime));
          final avgHour = bookingList.map((b) => b.departureTime.hour).fold<int>(0, (s, h) => s + h) ~/ bookingList.length;
          final dayMap = <int, int>{};
          for (final b in bookingList) {
            dayMap[b.departureTime.weekday] = (dayMap[b.departureTime.weekday] ?? 0) + 1;
          }
          final preferredDay = dayMap.entries.reduce((a, b) => a.value >= b.value ? a : b).key;

          return RecurringPattern(
            route: e.key,
            frequency: bookingList.length,
            preferredHour: avgHour,
            preferredWeekday: preferredDay,
            lastTrip: bookingList.last.departureTime,
          );
        })
        .toList()
      ..sort((a, b) => b.frequency.compareTo(a.frequency));
  }
}

class RideRecommendation {
  final RideModel ride;
  final double relevanceScore;
  final String reason;
  final double originProximityKm;
  final double destProximityKm;
  final double routeOverlapPercent;
  final bool isRecurringRoute;

  const RideRecommendation({
    required this.ride,
    required this.relevanceScore,
    required this.reason,
    required this.originProximityKm,
    required this.destProximityKm,
    required this.routeOverlapPercent,
    required this.isRecurringRoute,
  });
}

class RecurringPattern {
  final String route;
  final int frequency;
  final int preferredHour;
  final int preferredWeekday;
  final DateTime lastTrip;

  const RecurringPattern({
    required this.route,
    required this.frequency,
    required this.preferredHour,
    required this.preferredWeekday,
    required this.lastTrip,
  });

  String get weekdayName {
    const days = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[preferredWeekday];
  }
}
