class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String userRole; // 'passenger', 'driver', 'both'
  final String? carModel;
  final String? carPlate;
  final double rating;
  final int totalRides;
  final DateTime createdAt;

  UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.phone,
    this.userRole = 'both',
    this.carModel,
    this.carPlate,
    this.rating = 5.0,
    this.totalRides = 0,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'phone': phone,
      'userRole': userRole,
      'carModel': carModel,
      'carPlate': carPlate,
      'rating': rating,
      'totalRides': totalRides,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    return UserModel(
      uid: docId ?? map['uid'] ?? '',
      fullName: map['fullName'] ?? '',
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      userRole: map['userRole'] ?? 'both',
      carModel: map['carModel'],
      carPlate: map['carPlate'],
      rating: (map['rating'] is num) ? (map['rating'] as num).toDouble() : 5.0,
      totalRides: map['totalRides'] ?? 0,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  UserModel copyWith({
    String? uid,
    String? fullName,
    String? email,
    String? phone,
    String? userRole,
    String? carModel,
    bool clearCarModel = false,
    String? carPlate,
    bool clearCarPlate = false,
    double? rating,
    int? totalRides,
    DateTime? createdAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      userRole: userRole ?? this.userRole,
      carModel: clearCarModel ? null : (carModel ?? this.carModel),
      carPlate: clearCarPlate ? null : (carPlate ?? this.carPlate),
      rating: rating ?? this.rating,
      totalRides: totalRides ?? this.totalRides,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
