class RideModel {
  final String rideId;
  final String driverId;
  final String driverName;
  final String driverPhone;
  final String carModel;
  final String originCity;
  final String destinationCity;
  final String pickupPoint;
  final String dropPoint;
  final double? pickupLat;
  final double? pickupLon;
  final double? dropLat;
  final double? dropLon;
  final DateTime departureTime;
  final int totalSeats;
  final int availableSeats;
  final double pricePerSeat;
  final String notes;
  final String status; // 'scheduled', 'ongoing', 'completed', 'cancelled'
  final DateTime createdAt;

  RideModel({
    required this.rideId,
    required this.driverId,
    required this.driverName,
    required this.driverPhone,
    required this.carModel,
    required this.originCity,
    required this.destinationCity,
    required this.pickupPoint,
    required this.dropPoint,
    this.pickupLat,
    this.pickupLon,
    this.dropLat,
    this.dropLon,
    required this.departureTime,
    required this.totalSeats,
    required this.availableSeats,
    required this.pricePerSeat,
    this.notes = '',
    this.status = 'scheduled',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'rideId': rideId,
      'driverId': driverId,
      'driverName': driverName,
      'driverPhone': driverPhone,
      'carModel': carModel,
      'originCity': originCity,
      'destinationCity': destinationCity,
      'pickupPoint': pickupPoint,
      'dropPoint': dropPoint,
      'pickupLat': pickupLat,
      'pickupLon': pickupLon,
      'dropLat': dropLat,
      'dropLon': dropLon,
      'departureTime': departureTime.toIso8601String(),
      'totalSeats': totalSeats,
      'availableSeats': availableSeats,
      'pricePerSeat': pricePerSeat,
      'notes': notes,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory RideModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    return RideModel(
      rideId: docId ?? map['rideId'] ?? '',
      driverId: map['driverId'] ?? '',
      driverName: map['driverName'] ?? '',
      driverPhone: map['driverPhone'] ?? '',
      carModel: map['carModel'] ?? '',
      originCity: map['originCity'] ?? '',
      destinationCity: map['destinationCity'] ?? '',
      pickupPoint: map['pickupPoint'] ?? '',
      dropPoint: map['dropPoint'] ?? '',
      pickupLat: (map['pickupLat'] is num) ? (map['pickupLat'] as num).toDouble() : null,
      pickupLon: (map['pickupLon'] is num) ? (map['pickupLon'] as num).toDouble() : null,
      dropLat: (map['dropLat'] is num) ? (map['dropLat'] as num).toDouble() : null,
      dropLon: (map['dropLon'] is num) ? (map['dropLon'] as num).toDouble() : null,
      departureTime: map['departureTime'] != null
          ? DateTime.tryParse(map['departureTime']) ?? DateTime.now()
          : DateTime.now(),
      totalSeats: map['totalSeats'] ?? 3,
      availableSeats: map['availableSeats'] ?? 3,
      pricePerSeat: (map['pricePerSeat'] is num)
          ? (map['pricePerSeat'] as num).toDouble()
          : 0.0,
      notes: map['notes'] ?? '',
      status: map['status'] ?? 'scheduled',
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  RideModel copyWith({
    String? rideId,
    String? driverId,
    String? driverName,
    String? driverPhone,
    String? carModel,
    String? originCity,
    String? destinationCity,
    String? pickupPoint,
    String? dropPoint,
    double? pickupLat,
    double? pickupLon,
    double? dropLat,
    double? dropLon,
    DateTime? departureTime,
    int? totalSeats,
    int? availableSeats,
    double? pricePerSeat,
    String? notes,
    String? status,
    DateTime? createdAt,
  }) {
    return RideModel(
      rideId: rideId ?? this.rideId,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      driverPhone: driverPhone ?? this.driverPhone,
      carModel: carModel ?? this.carModel,
      originCity: originCity ?? this.originCity,
      destinationCity: destinationCity ?? this.destinationCity,
      pickupPoint: pickupPoint ?? this.pickupPoint,
      dropPoint: dropPoint ?? this.dropPoint,
      pickupLat: pickupLat ?? this.pickupLat,
      pickupLon: pickupLon ?? this.pickupLon,
      dropLat: dropLat ?? this.dropLat,
      dropLon: dropLon ?? this.dropLon,
      departureTime: departureTime ?? this.departureTime,
      totalSeats: totalSeats ?? this.totalSeats,
      availableSeats: availableSeats ?? this.availableSeats,
      pricePerSeat: pricePerSeat ?? this.pricePerSeat,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
