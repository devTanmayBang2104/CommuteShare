class BookingModel {
  final String bookingId;
  final String rideId;
  final String driverId;
  final String passengerId;
  final String passengerName;
  final String passengerPhone;
  final String driverName;
  final String originCity;
  final String destinationCity;
  final DateTime departureTime;
  final int seatsBooked;
  final double totalPrice;
  final String status; // 'confirmed', 'in_progress', 'completed', 'cancelled'
  final DateTime bookedAt;
  final double? rating; // 1.0 - 5.0 star rating given by passenger
  final String otp; // 4-digit ride verification code

  BookingModel({
    required this.bookingId,
    required this.rideId,
    this.driverId = '',
    required this.passengerId,
    required this.passengerName,
    required this.passengerPhone,
    required this.driverName,
    required this.originCity,
    required this.destinationCity,
    required this.departureTime,
    required this.seatsBooked,
    required this.totalPrice,
    this.status = 'confirmed',
    required this.bookedAt,
    this.rating,
    this.otp = '4829',
  });

  static String generateFallbackOtp(String seed) {
    if (seed.isEmpty) return '4829';
    final val = (seed.hashCode.abs() % 9000) + 1000;
    return val.toString();
  }

  bool verifyOtp(String candidate) {
    if (candidate.trim().isEmpty) return false;
    return otp.trim() == candidate.trim();
  }

  Map<String, dynamic> toMap() {
    final map = {
      'bookingId': bookingId,
      'rideId': rideId,
      'driverId': driverId,
      'passengerId': passengerId,
      'passengerName': passengerName,
      'passengerPhone': passengerPhone,
      'driverName': driverName,
      'originCity': originCity,
      'destinationCity': destinationCity,
      'departureTime': departureTime.toIso8601String(),
      'seatsBooked': seatsBooked,
      'totalPrice': totalPrice,
      'status': status,
      'bookedAt': bookedAt.toIso8601String(),
      'otp': otp,
    };
    if (rating != null) {
      map['rating'] = rating!;
    }
    return map;
  }

  factory BookingModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    final id = docId ?? map['bookingId'] ?? '';
    return BookingModel(
      bookingId: id,
      rideId: map['rideId'] ?? '',
      driverId: map['driverId'] ?? '',
      passengerId: map['passengerId'] ?? '',
      passengerName: map['passengerName'] ?? '',
      passengerPhone: map['passengerPhone'] ?? '',
      driverName: map['driverName'] ?? '',
      originCity: map['originCity'] ?? '',
      destinationCity: map['destinationCity'] ?? '',
      departureTime: map['departureTime'] != null
          ? DateTime.tryParse(map['departureTime']) ?? DateTime.now()
          : DateTime.now(),
      seatsBooked: map['seatsBooked'] ?? 1,
      totalPrice: (map['totalPrice'] is num)
          ? (map['totalPrice'] as num).toDouble()
          : 0.0,
      status: map['status'] ?? 'confirmed',
      bookedAt: map['bookedAt'] != null
          ? DateTime.tryParse(map['bookedAt']) ?? DateTime.now()
          : DateTime.now(),
      rating: (map['rating'] is num) ? (map['rating'] as num).toDouble() : null,
      otp: map['otp']?.toString() ?? generateFallbackOtp(id),
    );
  }

  BookingModel copyWith({
    String? bookingId,
    String? rideId,
    String? driverId,
    String? passengerId,
    String? passengerName,
    String? passengerPhone,
    String? driverName,
    String? originCity,
    String? destinationCity,
    DateTime? departureTime,
    int? seatsBooked,
    double? totalPrice,
    String? status,
    DateTime? bookedAt,
    double? rating,
    String? otp,
  }) {
    return BookingModel(
      bookingId: bookingId ?? this.bookingId,
      rideId: rideId ?? this.rideId,
      driverId: driverId ?? this.driverId,
      passengerId: passengerId ?? this.passengerId,
      passengerName: passengerName ?? this.passengerName,
      passengerPhone: passengerPhone ?? this.passengerPhone,
      driverName: driverName ?? this.driverName,
      originCity: originCity ?? this.originCity,
      destinationCity: destinationCity ?? this.destinationCity,
      departureTime: departureTime ?? this.departureTime,
      seatsBooked: seatsBooked ?? this.seatsBooked,
      totalPrice: totalPrice ?? this.totalPrice,
      status: status ?? this.status,
      bookedAt: bookedAt ?? this.bookedAt,
      rating: rating ?? this.rating,
      otp: otp ?? this.otp,
    );
  }
}
