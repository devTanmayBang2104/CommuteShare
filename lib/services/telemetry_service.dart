import 'dart:async';
import 'dart:math';
import '../models/telemetry_models.dart';

class RouteWaypoint {
  final String name;
  final double latitude;
  final double longitude;
  final double distanceFromStartKm;

  const RouteWaypoint({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.distanceFromStartKm,
  });
}

class TelemetryService {
  static final TelemetryService _instance = TelemetryService._internal();
  factory TelemetryService() => _instance;
  TelemetryService._internal();

  final Map<String, TripTelemetryModel> _latestTelemetry = {};
  final List<GeofenceAlertModel> _alerts = [];
  final StreamController<TripTelemetryModel> _telemetryStreamController =
      StreamController<TripTelemetryModel>.broadcast();
  final StreamController<GeofenceAlertModel> _alertStreamController =
      StreamController<GeofenceAlertModel>.broadcast();

  Stream<TripTelemetryModel> get telemetryStream => _telemetryStreamController.stream;
  Stream<GeofenceAlertModel> get alertStream => _alertStreamController.stream;
  List<GeofenceAlertModel> get allAlerts => List.unmodifiable(_alerts);

  // Standard Mumbai-Pune Corridor Waypoints
  static const List<RouteWaypoint> mumbaiPuneWaypoints = [
    RouteWaypoint(name: 'Dadar, Mumbai', latitude: 19.0176, longitude: 72.8468, distanceFromStartKm: 0.0),
    RouteWaypoint(name: 'Vashi Creek Bridge', latitude: 19.0626, longitude: 72.9978, distanceFromStartKm: 22.0),
    RouteWaypoint(name: 'Kalamboli Expressway Entry', latitude: 19.0222, longitude: 73.1089, distanceFromStartKm: 38.0),
    RouteWaypoint(name: 'Khalapur Toll Plaza', latitude: 18.8350, longitude: 73.2850, distanceFromStartKm: 65.0),
    RouteWaypoint(name: 'Lonavala Ghat Pass', latitude: 18.7557, longitude: 73.4091, distanceFromStartKm: 92.0),
    RouteWaypoint(name: 'Urse Toll Plaza', latitude: 18.7020, longitude: 73.6620, distanceFromStartKm: 120.0),
    RouteWaypoint(name: 'Wakad Bridge, Pune', latitude: 18.5987, longitude: 73.7686, distanceFromStartKm: 138.0),
    RouteWaypoint(name: 'Shivajinagar, Pune', latitude: 18.5314, longitude: 73.8446, distanceFromStartKm: 150.0),
  ];

  /// Calculates Haversine distance in kilometers between two lat/lng coordinates
  double calculateDistanceKm(double lat1, double lon1, double lat2, double lon2) {
    const p = 0.017453292519943295; // Math.PI / 180
    final a = 0.5 -
        cos((lat2 - lat1) * p) / 2 +
        cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lon2 - lon1) * p)) / 2;
    return 12742 * asin(sqrt(a)); // 2 * R; R = 6371 km
  }

  /// Calculates minimum distance from a coordinate to a route corridor polyline
  double calculateDeviationFromCorridor(
    double lat,
    double lon,
    List<RouteWaypoint> corridor,
  ) {
    if (corridor.isEmpty) return 0.0;
    double minDistance = double.infinity;
    for (final wp in corridor) {
      final dist = calculateDistanceKm(lat, lon, wp.latitude, wp.longitude);
      if (dist < minDistance) {
        minDistance = dist;
      }
    }
    return minDistance;
  }

  /// Emits a live telemetry update and runs geofence safety checks
  TripTelemetryModel recordTelemetry({
    required String rideId,
    required String driverId,
    required double latitude,
    required double longitude,
    required double speedKmH,
    required double heading,
    List<RouteWaypoint> corridor = mumbaiPuneWaypoints,
  }) {
    final deviationKm = calculateDeviationFromCorridor(latitude, longitude, corridor);

    // Identify closest milestone
    RouteWaypoint closest = corridor.first;
    double closestDist = double.infinity;
    for (final wp in corridor) {
      final d = calculateDistanceKm(latitude, longitude, wp.latitude, wp.longitude);
      if (d < closestDist) {
        closestDist = d;
        closest = wp;
      }
    }

    final totalRouteDist = corridor.isNotEmpty ? corridor.last.distanceFromStartKm : 150.0;
    final covered = min(closest.distanceFromStartKm, totalRouteDist);
    final remaining = max(0.0, totalRouteDist - covered);
    final eta = speedKmH > 10 ? ((remaining / speedKmH) * 60).round() : 90;

    final telemetry = TripTelemetryModel(
      telemetryId: 'tel_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(999)}',
      rideId: rideId,
      driverId: driverId,
      currentLatitude: latitude,
      currentLongitude: longitude,
      speedKmH: speedKmH,
      heading: heading,
      currentMilestone: closest.name,
      etaMinutesRemaining: eta,
      distanceCoveredKm: double.parse(covered.toStringAsFixed(1)),
      distanceRemainingKm: double.parse(remaining.toStringAsFixed(1)),
      timestamp: DateTime.now(),
    );

    _latestTelemetry[rideId] = telemetry;
    _telemetryStreamController.add(telemetry);

    // Geofence Deviation Check: Alert if deviation exceeds 3.5 km
    if (deviationKm > 3.5) {
      final alert = GeofenceAlertModel(
        alertId: 'alert_${DateTime.now().millisecondsSinceEpoch}',
        rideId: rideId,
        alertType: 'corridor_deviation',
        severity: deviationKm > 8.0 ? 'critical' : 'warning',
        deviationDistanceKm: double.parse(deviationKm.toStringAsFixed(2)),
        description: 'Vehicle deviated ${deviationKm.toStringAsFixed(1)}km from designated route corridor near ${closest.name}',
        detectedAt: DateTime.now(),
      );
      _alerts.insert(0, alert);
      _alertStreamController.add(alert);
    }

    // Speeding Check: Alert if speed exceeds 110 km/h (Expressway limit is 100 km/h)
    if (speedKmH > 110.0) {
      final alert = GeofenceAlertModel(
        alertId: 'alert_spd_${DateTime.now().millisecondsSinceEpoch}',
        rideId: rideId,
        alertType: 'overspeeding',
        severity: speedKmH > 130.0 ? 'critical' : 'warning',
        deviationDistanceKm: 0.0,
        description: 'Vehicle overspeed detected: ${speedKmH.toStringAsFixed(0)} km/h (Limit: 100 km/h)',
        detectedAt: DateTime.now(),
      );
      _alerts.insert(0, alert);
      _alertStreamController.add(alert);
    }

    return telemetry;
  }

  TripTelemetryModel? getLatestTelemetry(String rideId) {
    if (_latestTelemetry.containsKey(rideId)) {
      return _latestTelemetry[rideId];
    }
    // Return a default baseline telemetry for demo/testing
    final baseline = TripTelemetryModel(
      telemetryId: 'tel_init_$rideId',
      rideId: rideId,
      driverId: 'driver_default',
      currentLatitude: 18.8350,
      currentLongitude: 73.2850,
      speedKmH: 82.5,
      heading: 135.0,
      currentMilestone: 'Khalapur Toll Plaza',
      etaMinutesRemaining: 55,
      distanceCoveredKm: 65.0,
      distanceRemainingKm: 85.0,
      timestamp: DateTime.now(),
    );
    _latestTelemetry[rideId] = baseline;
    return baseline;
  }

  void acknowledgeAlert(String alertId) {
    final idx = _alerts.indexWhere((a) => a.alertId == alertId);
    if (idx != -1) {
      _alerts[idx] = _alerts[idx].copyWith(isAcknowledged: true);
    }
  }

  void clearAlerts() {
    _alerts.clear();
  }
}
