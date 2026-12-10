/// Represents a commuter's active recurring subscription pass
class CommuterPassModel {
  final String passId;
  final String userId;
  final String userName;
  final String routeOrigin;
  final String routeDestination;
  final String preferredTime; // e.g. "08:30 AM"
  final List<String> recurringDays; // ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']
  final String passType; // 'weekly', 'monthly', 'quarterly'
  final double basePricePerTripInr;
  final double discountPercent; // e.g. 15.0% for weekly, 25.0% for monthly
  final double totalPassPriceInr;
  final int totalRidesAllocated;
  final int ridesCompleted;
  final DateTime validFrom;
  final DateTime validUntil;
  final String status; // 'active', 'paused', 'expired'
  final List<String> blackoutDates; // skipped dates (holidays, leaves)

  const CommuterPassModel({
    required this.passId,
    required this.userId,
    required this.userName,
    required this.routeOrigin,
    required this.routeDestination,
    required this.preferredTime,
    required this.recurringDays,
    required this.passType,
    required this.basePricePerTripInr,
    required this.discountPercent,
    required this.totalPassPriceInr,
    required this.totalRidesAllocated,
    this.ridesCompleted = 0,
    required this.validFrom,
    required this.validUntil,
    this.status = 'active',
    this.blackoutDates = const [],
  });

  int get remainingRides => totalRidesAllocated - ridesCompleted;

  CommuterPassModel copyWith({
    String? passId,
    String? userId,
    String? userName,
    String? routeOrigin,
    String? routeDestination,
    String? preferredTime,
    List<String>? recurringDays,
    String? passType,
    double? basePricePerTripInr,
    double? discountPercent,
    double? totalPassPriceInr,
    int? totalRidesAllocated,
    int? ridesCompleted,
    DateTime? validFrom,
    DateTime? validUntil,
    String? status,
    List<String>? blackoutDates,
  }) {
    return CommuterPassModel(
      passId: passId ?? this.passId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      routeOrigin: routeOrigin ?? this.routeOrigin,
      routeDestination: routeDestination ?? this.routeDestination,
      preferredTime: preferredTime ?? this.preferredTime,
      recurringDays: recurringDays ?? this.recurringDays,
      passType: passType ?? this.passType,
      basePricePerTripInr: basePricePerTripInr ?? this.basePricePerTripInr,
      discountPercent: discountPercent ?? this.discountPercent,
      totalPassPriceInr: totalPassPriceInr ?? this.totalPassPriceInr,
      totalRidesAllocated: totalRidesAllocated ?? this.totalRidesAllocated,
      ridesCompleted: ridesCompleted ?? this.ridesCompleted,
      validFrom: validFrom ?? this.validFrom,
      validUntil: validUntil ?? this.validUntil,
      status: status ?? this.status,
      blackoutDates: blackoutDates ?? this.blackoutDates,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'passId': passId,
      'userId': userId,
      'userName': userName,
      'routeOrigin': routeOrigin,
      'routeDestination': routeDestination,
      'preferredTime': preferredTime,
      'recurringDays': recurringDays,
      'passType': passType,
      'basePricePerTripInr': basePricePerTripInr,
      'discountPercent': discountPercent,
      'totalPassPriceInr': totalPassPriceInr,
      'totalRidesAllocated': totalRidesAllocated,
      'ridesCompleted': ridesCompleted,
      'validFrom': validFrom.toIso8601String(),
      'validUntil': validUntil.toIso8601String(),
      'status': status,
      'blackoutDates': blackoutDates,
    };
  }

  factory CommuterPassModel.fromMap(Map<String, dynamic> map) {
    return CommuterPassModel(
      passId: map['passId'] ?? '',
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      routeOrigin: map['routeOrigin'] ?? '',
      routeDestination: map['routeDestination'] ?? '',
      preferredTime: map['preferredTime'] ?? '08:00 AM',
      recurringDays: List<String>.from(map['recurringDays'] ?? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']),
      passType: map['passType'] ?? 'monthly',
      basePricePerTripInr: (map['basePricePerTripInr'] as num?)?.toDouble() ?? 250.0,
      discountPercent: (map['discountPercent'] as num?)?.toDouble() ?? 20.0,
      totalPassPriceInr: (map['totalPassPriceInr'] as num?)?.toDouble() ?? 4000.0,
      totalRidesAllocated: (map['totalRidesAllocated'] as num?)?.toInt() ?? 20,
      ridesCompleted: (map['ridesCompleted'] as num?)?.toInt() ?? 0,
      validFrom: map['validFrom'] != null ? DateTime.parse(map['validFrom']) : DateTime.now(),
      validUntil: map['validUntil'] != null ? DateTime.parse(map['validUntil']) : DateTime.now().add(const Duration(days: 30)),
      status: map['status'] ?? 'active',
      blackoutDates: List<String>.from(map['blackoutDates'] ?? []),
    );
  }
}

/// Represents a persistent driver-passenger recurring pool
class SubscriptionPoolModel {
  final String poolId;
  final String poolName;
  final String origin;
  final String destination;
  final String driverId;
  final String driverName;
  final String departureTime;
  final List<String> operationalDays;
  final int totalCapacity;
  final List<String> subscribedPassengerIds;
  final bool isFull;

  const SubscriptionPoolModel({
    required this.poolId,
    required this.poolName,
    required this.origin,
    required this.destination,
    required this.driverId,
    required this.driverName,
    required this.departureTime,
    required this.operationalDays,
    required this.totalCapacity,
    required this.subscribedPassengerIds,
    required this.isFull,
  });

  Map<String, dynamic> toMap() {
    return {
      'poolId': poolId,
      'poolName': poolName,
      'origin': origin,
      'destination': destination,
      'driverId': driverId,
      'driverName': driverName,
      'departureTime': departureTime,
      'operationalDays': operationalDays,
      'totalCapacity': totalCapacity,
      'subscribedPassengerIds': subscribedPassengerIds,
      'isFull': isFull,
    };
  }

  factory SubscriptionPoolModel.fromMap(Map<String, dynamic> map) {
    final passengers = List<String>.from(map['subscribedPassengerIds'] ?? []);
    final cap = (map['totalCapacity'] as num?)?.toInt() ?? 3;
    return SubscriptionPoolModel(
      poolId: map['poolId'] ?? '',
      poolName: map['poolName'] ?? '',
      origin: map['origin'] ?? '',
      destination: map['destination'] ?? '',
      driverId: map['driverId'] ?? '',
      driverName: map['driverName'] ?? '',
      departureTime: map['departureTime'] ?? '08:00 AM',
      operationalDays: List<String>.from(map['operationalDays'] ?? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']),
      totalCapacity: cap,
      subscribedPassengerIds: passengers,
      isFull: passengers.length >= cap,
    );
  }
}
