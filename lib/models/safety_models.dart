class EmergencyContactModel {
  final String contactId;
  final String userId;
  final String name;
  final String phone;
  final String relationship;
  final DateTime addedAt;

  EmergencyContactModel({
    required this.contactId,
    required this.userId,
    required this.name,
    required this.phone,
    this.relationship = 'Emergency Contact',
    required this.addedAt,
  });

  Map<String, dynamic> toMap() => {
    'contactId': contactId,
    'userId': userId,
    'name': name,
    'phone': phone,
    'relationship': relationship,
    'addedAt': addedAt.toIso8601String(),
  };

  factory EmergencyContactModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    return EmergencyContactModel(
      contactId: docId ?? map['contactId'] ?? '',
      userId: map['userId'] ?? '',
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      relationship: map['relationship'] ?? 'Emergency Contact',
      addedAt: map['addedAt'] != null
          ? DateTime.tryParse(map['addedAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class SosAlertModel {
  final String alertId;
  final String userId;
  final String userName;
  final String rideId;
  final String bookingId;
  final double? latitude;
  final double? longitude;
  final String alertType; // 'sos', 'accident', 'breakdown', 'harassment'
  final String status; // 'active', 'resolved', 'escalated'
  final String? description;
  final DateTime triggeredAt;
  final DateTime? resolvedAt;
  final List<String> notifiedContacts;

  SosAlertModel({
    required this.alertId,
    required this.userId,
    required this.userName,
    required this.rideId,
    this.bookingId = '',
    this.latitude,
    this.longitude,
    this.alertType = 'sos',
    this.status = 'active',
    this.description,
    required this.triggeredAt,
    this.resolvedAt,
    this.notifiedContacts = const [],
  });

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'alertId': alertId,
      'userId': userId,
      'userName': userName,
      'rideId': rideId,
      'bookingId': bookingId,
      'alertType': alertType,
      'status': status,
      'triggeredAt': triggeredAt.toIso8601String(),
      'notifiedContacts': notifiedContacts,
    };
    if (latitude != null) map['latitude'] = latitude;
    if (longitude != null) map['longitude'] = longitude;
    if (description != null) map['description'] = description;
    if (resolvedAt != null) map['resolvedAt'] = resolvedAt!.toIso8601String();
    return map;
  }

  factory SosAlertModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    return SosAlertModel(
      alertId: docId ?? map['alertId'] ?? '',
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      rideId: map['rideId'] ?? '',
      bookingId: map['bookingId'] ?? '',
      latitude: (map['latitude'] is num) ? (map['latitude'] as num).toDouble() : null,
      longitude: (map['longitude'] is num) ? (map['longitude'] as num).toDouble() : null,
      alertType: map['alertType'] ?? 'sos',
      status: map['status'] ?? 'active',
      description: map['description'],
      triggeredAt: map['triggeredAt'] != null
          ? DateTime.tryParse(map['triggeredAt']) ?? DateTime.now()
          : DateTime.now(),
      resolvedAt: map['resolvedAt'] != null
          ? DateTime.tryParse(map['resolvedAt'])
          : null,
      notifiedContacts: (map['notifiedContacts'] is List)
          ? List<String>.from(map['notifiedContacts'])
          : [],
    );
  }

  SosAlertModel copyWith({
    String? status,
    DateTime? resolvedAt,
    String? description,
  }) {
    return SosAlertModel(
      alertId: alertId,
      userId: userId,
      userName: userName,
      rideId: rideId,
      bookingId: bookingId,
      latitude: latitude,
      longitude: longitude,
      alertType: alertType,
      status: status ?? this.status,
      description: description ?? this.description,
      triggeredAt: triggeredAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      notifiedContacts: notifiedContacts,
    );
  }
}

class FareSplitModel {
  final String splitId;
  final String rideId;
  final String payerId;
  final String payerName;
  final String receiverId;
  final String receiverName;
  final double amount;
  final double baseFare;
  final double distanceSurcharge;
  final double peakHourMultiplier;
  final int seatsBooked;
  final String status; // 'pending', 'settled', 'disputed'
  final DateTime createdAt;
  final DateTime? settledAt;

  FareSplitModel({
    required this.splitId,
    required this.rideId,
    required this.payerId,
    required this.payerName,
    required this.receiverId,
    required this.receiverName,
    required this.amount,
    this.baseFare = 0,
    this.distanceSurcharge = 0,
    this.peakHourMultiplier = 1.0,
    this.seatsBooked = 1,
    this.status = 'pending',
    required this.createdAt,
    this.settledAt,
  });

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'splitId': splitId,
      'rideId': rideId,
      'payerId': payerId,
      'payerName': payerName,
      'receiverId': receiverId,
      'receiverName': receiverName,
      'amount': amount,
      'baseFare': baseFare,
      'distanceSurcharge': distanceSurcharge,
      'peakHourMultiplier': peakHourMultiplier,
      'seatsBooked': seatsBooked,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
    };
    if (settledAt != null) map['settledAt'] = settledAt!.toIso8601String();
    return map;
  }

  factory FareSplitModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    return FareSplitModel(
      splitId: docId ?? map['splitId'] ?? '',
      rideId: map['rideId'] ?? '',
      payerId: map['payerId'] ?? '',
      payerName: map['payerName'] ?? '',
      receiverId: map['receiverId'] ?? '',
      receiverName: map['receiverName'] ?? '',
      amount: (map['amount'] is num) ? (map['amount'] as num).toDouble() : 0,
      baseFare: (map['baseFare'] is num) ? (map['baseFare'] as num).toDouble() : 0,
      distanceSurcharge: (map['distanceSurcharge'] is num) ? (map['distanceSurcharge'] as num).toDouble() : 0,
      peakHourMultiplier: (map['peakHourMultiplier'] is num) ? (map['peakHourMultiplier'] as num).toDouble() : 1.0,
      seatsBooked: map['seatsBooked'] ?? 1,
      status: map['status'] ?? 'pending',
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
      settledAt: map['settledAt'] != null ? DateTime.tryParse(map['settledAt']) : null,
    );
  }

  FareSplitModel copyWith({String? status, DateTime? settledAt}) {
    return FareSplitModel(
      splitId: splitId,
      rideId: rideId,
      payerId: payerId,
      payerName: payerName,
      receiverId: receiverId,
      receiverName: receiverName,
      amount: amount,
      baseFare: baseFare,
      distanceSurcharge: distanceSurcharge,
      peakHourMultiplier: peakHourMultiplier,
      seatsBooked: seatsBooked,
      status: status ?? this.status,
      createdAt: createdAt,
      settledAt: settledAt ?? this.settledAt,
    );
  }
}
