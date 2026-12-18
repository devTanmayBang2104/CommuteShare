import '../core/security/otp_crypto.dart';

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
  final String otp; // 4-digit ride verification code (masked as '****' on remote driver views)
  final String otpHash; // SHA-256(bookingId:otp) digest for verification without exposing plaintext

  factory BookingModel({
    required String bookingId,
    required String rideId,
    String driverId = '',
    required String passengerId,
    required String passengerName,
    required String passengerPhone,
    required String driverName,
    required String originCity,
    required String destinationCity,
    required DateTime departureTime,
    required int seatsBooked,
    required double totalPrice,
    String status = 'confirmed',
    required DateTime bookedAt,
    double? rating,
    String? otp,
    String? otpHash,
  }) {
    final resolvedOtp = (otp != null && otp.isNotEmpty)
        ? otp
        : ((otpHash != null && otpHash.isNotEmpty)
            ? '****'
            : OtpCrypto.generateSecureOtp());
    final resolvedHash = (otpHash != null && otpHash.isNotEmpty)
        ? otpHash
        : (resolvedOtp == '****'
            ? ''
            : OtpCrypto.hashBookingOtp(bookingId, resolvedOtp));
    return BookingModel._(
      bookingId: bookingId,
      rideId: rideId,
      driverId: driverId,
      passengerId: passengerId,
      passengerName: passengerName,
      passengerPhone: passengerPhone,
      driverName: driverName,
      originCity: originCity,
      destinationCity: destinationCity,
      departureTime: departureTime,
      seatsBooked: seatsBooked,
      totalPrice: totalPrice,
      status: status,
      bookedAt: bookedAt,
      rating: rating,
      otp: resolvedOtp,
      otpHash: resolvedHash,
    );
  }

  BookingModel._({
    required this.bookingId,
    required this.rideId,
    required this.driverId,
    required this.passengerId,
    required this.passengerName,
    required this.passengerPhone,
    required this.driverName,
    required this.originCity,
    required this.destinationCity,
    required this.departureTime,
    required this.seatsBooked,
    required this.totalPrice,
    required this.status,
    required this.bookedAt,
    required this.rating,
    required this.otp,
    required this.otpHash,
  });

  /// Generates a cryptographically random 4-digit OTP (non-predictable).
  static String generateFallbackOtp([String _ = '']) {
    return OtpCrypto.generateSecureOtp();
  }

  /// Verifies [candidate] against the stored [otpHash] in constant time
  /// when running offline/local verification. Remote deployments strip [otpHash]
  /// from driver views and delegate verification to Cloud Functions.
  bool verifyOtp(String candidate) {
    final trimmed = candidate.trim();
    if (trimmed.isEmpty || otpHash.isEmpty) return false;
    final candidateHash = OtpCrypto.hashBookingOtp(bookingId, trimmed);
    return OtpCrypto.constantTimeEquals(otpHash, candidateHash);
  }

  /// Returns a driver-safe copy where both plaintext [otp] and [otpHash]
  /// are redacted so drivers cannot attempt offline PIN recovery.
  BookingModel redactedForDriver() {
    return BookingModel._(
      bookingId: bookingId,
      rideId: rideId,
      driverId: driverId,
      passengerId: passengerId,
      passengerName: passengerName,
      passengerPhone: passengerPhone,
      driverName: driverName,
      originCity: originCity,
      destinationCity: destinationCity,
      departureTime: departureTime,
      seatsBooked: seatsBooked,
      totalPrice: totalPrice,
      status: status,
      bookedAt: bookedAt,
      rating: rating,
      otp: '****',
      otpHash: '',
    );
  }

  Map<String, dynamic> toMap({
    bool includePlainOtp = true,
    bool includeOtpHash = true,
  }) {
    final map = <String, dynamic>{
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
    };
    if (includeOtpHash && otpHash.isNotEmpty) {
      map['otpHash'] = otpHash;
    }
    if (includePlainOtp) {
      map['otp'] = otp;
    }
    if (rating != null) {
      map['rating'] = rating!;
    }
    return map;
  }

  factory BookingModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    final id = (docId ?? map['bookingId'] ?? '').toString();
    final rawOtp = map['otp']?.toString();
    final rawHash = map['otpHash']?.toString();
    final effectiveOtp = (rawOtp != null && rawOtp.isNotEmpty)
        ? rawOtp
        : (rawHash != null && rawHash.isNotEmpty ? '****' : generateFallbackOtp(id));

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
      otp: effectiveOtp,
      otpHash: rawHash,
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
    String? otpHash,
  }) {
    final nextId = bookingId ?? this.bookingId;
    final nextOtp = otp ?? this.otp;
    final nextHash = otpHash ??
        (otp != null && otp != '****'
            ? OtpCrypto.hashBookingOtp(nextId, nextOtp)
            : this.otpHash);

    return BookingModel(
      bookingId: nextId,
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
      otp: nextOtp,
      otpHash: nextHash,
    );
  }
}
