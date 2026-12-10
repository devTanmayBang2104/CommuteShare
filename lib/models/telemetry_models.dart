/// Represents a live telemetry ping from a vehicle on a trip
class TripTelemetryModel {
  final String telemetryId;
  final String rideId;
  final String driverId;
  final double currentLatitude;
  final double currentLongitude;
  final double speedKmH;
  final double heading; // 0-360 degrees
  final String currentMilestone;
  final int etaMinutesRemaining;
  final double distanceCoveredKm;
  final double distanceRemainingKm;
  final DateTime timestamp;

  const TripTelemetryModel({
    required this.telemetryId,
    required this.rideId,
    required this.driverId,
    required this.currentLatitude,
    required this.currentLongitude,
    required this.speedKmH,
    required this.heading,
    required this.currentMilestone,
    required this.etaMinutesRemaining,
    required this.distanceCoveredKm,
    required this.distanceRemainingKm,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'telemetryId': telemetryId,
      'rideId': rideId,
      'driverId': driverId,
      'currentLatitude': currentLatitude,
      'currentLongitude': currentLongitude,
      'speedKmH': speedKmH,
      'heading': heading,
      'currentMilestone': currentMilestone,
      'etaMinutesRemaining': etaMinutesRemaining,
      'distanceCoveredKm': distanceCoveredKm,
      'distanceRemainingKm': distanceRemainingKm,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory TripTelemetryModel.fromMap(Map<String, dynamic> map) {
    return TripTelemetryModel(
      telemetryId: map['telemetryId'] ?? '',
      rideId: map['rideId'] ?? '',
      driverId: map['driverId'] ?? '',
      currentLatitude: (map['currentLatitude'] as num?)?.toDouble() ?? 0.0,
      currentLongitude: (map['currentLongitude'] as num?)?.toDouble() ?? 0.0,
      speedKmH: (map['speedKmH'] as num?)?.toDouble() ?? 0.0,
      heading: (map['heading'] as num?)?.toDouble() ?? 0.0,
      currentMilestone: map['currentMilestone'] ?? 'En Route',
      etaMinutesRemaining: (map['etaMinutesRemaining'] as num?)?.toInt() ?? 0,
      distanceCoveredKm: (map['distanceCoveredKm'] as num?)?.toDouble() ?? 0.0,
      distanceRemainingKm: (map['distanceRemainingKm'] as num?)?.toDouble() ?? 0.0,
      timestamp: map['timestamp'] != null
          ? DateTime.parse(map['timestamp'])
          : DateTime.now(),
    );
  }
}

/// Represents an automated geofence or safety alert emitted during trip tracking
class GeofenceAlertModel {
  final String alertId;
  final String rideId;
  final String alertType; // corridor_deviation, overspeeding, unplanned_stoppage, corridor_reentry
  final String severity; // info, warning, critical
  final double deviationDistanceKm;
  final String description;
  final DateTime detectedAt;
  final bool isAcknowledged;

  const GeofenceAlertModel({
    required this.alertId,
    required this.rideId,
    required this.alertType,
    required this.severity,
    required this.deviationDistanceKm,
    required this.description,
    required this.detectedAt,
    this.isAcknowledged = false,
  });

  GeofenceAlertModel copyWith({
    String? alertId,
    String? rideId,
    String? alertType,
    String? severity,
    double? deviationDistanceKm,
    String? description,
    DateTime? detectedAt,
    bool? isAcknowledged,
  }) {
    return GeofenceAlertModel(
      alertId: alertId ?? this.alertId,
      rideId: rideId ?? this.rideId,
      alertType: alertType ?? this.alertType,
      severity: severity ?? this.severity,
      deviationDistanceKm: deviationDistanceKm ?? this.deviationDistanceKm,
      description: description ?? this.description,
      detectedAt: detectedAt ?? this.detectedAt,
      isAcknowledged: isAcknowledged ?? this.isAcknowledged,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'alertId': alertId,
      'rideId': rideId,
      'alertType': alertType,
      'severity': severity,
      'deviationDistanceKm': deviationDistanceKm,
      'description': description,
      'detectedAt': detectedAt.toIso8601String(),
      'isAcknowledged': isAcknowledged,
    };
  }

  factory GeofenceAlertModel.fromMap(Map<String, dynamic> map) {
    return GeofenceAlertModel(
      alertId: map['alertId'] ?? '',
      rideId: map['rideId'] ?? '',
      alertType: map['alertType'] ?? 'corridor_deviation',
      severity: map['severity'] ?? 'warning',
      deviationDistanceKm: (map['deviationDistanceKm'] as num?)?.toDouble() ?? 0.0,
      description: map['description'] ?? '',
      detectedAt: map['detectedAt'] != null
          ? DateTime.parse(map['detectedAt'])
          : DateTime.now(),
      isAcknowledged: map['isAcknowledged'] ?? false,
    );
  }
}
