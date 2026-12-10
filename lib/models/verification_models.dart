/// Model representing a driver's verification credentials and KYC status
class DriverCredentialsModel {
  final String driverId;
  final String driverName;
  final String drivingLicenseNumber;
  final DateTime? dlExpiryDate;
  final bool dlVerified;
  final String aadhaarMasked;
  final bool aadhaarVerified;
  final String rcNumber;
  final String vehicleModel;
  final bool rcVerified;
  final String insurancePolicyNumber;
  final DateTime? insuranceExpiryDate;
  final bool insuranceVerified;
  final String backgroundCheckStatus; // 'unsubmitted', 'pending', 'cleared', 'rejected'
  final int completedTripsCount;
  final double averageRating;
  final int trustScore; // 0 to 100
  final String verificationBadge; // 'unverified', 'silver', 'gold', 'platinum'
  final DateTime? verifiedAt;

  /// UIDAI Privacy-Compliant Display: Never exposes real Aadhaar digits to customers/public
  String get aadhaarPrivacySafeDisplay => aadhaarVerified
      ? '●●●● Verified & Vault Encrypted'
      : 'Unverified';

  const DriverCredentialsModel({
    required this.driverId,
    required this.driverName,
    required this.drivingLicenseNumber,
    this.dlExpiryDate,
    this.dlVerified = false,
    required this.aadhaarMasked,
    this.aadhaarVerified = false,
    required this.rcNumber,
    required this.vehicleModel,
    this.rcVerified = false,
    required this.insurancePolicyNumber,
    this.insuranceExpiryDate,
    this.insuranceVerified = false,
    this.backgroundCheckStatus = 'unsubmitted',
    this.completedTripsCount = 0,
    this.averageRating = 5.0,
    this.trustScore = 0,
    this.verificationBadge = 'unverified',
    this.verifiedAt,
  });

  DriverCredentialsModel copyWith({
    String? driverId,
    String? driverName,
    String? drivingLicenseNumber,
    DateTime? dlExpiryDate,
    bool? dlVerified,
    String? aadhaarMasked,
    bool? aadhaarVerified,
    String? rcNumber,
    String? vehicleModel,
    bool? rcVerified,
    String? insurancePolicyNumber,
    DateTime? insuranceExpiryDate,
    bool? insuranceVerified,
    String? backgroundCheckStatus,
    int? completedTripsCount,
    double? averageRating,
    int? trustScore,
    String? verificationBadge,
    DateTime? verifiedAt,
  }) {
    return DriverCredentialsModel(
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      drivingLicenseNumber: drivingLicenseNumber ?? this.drivingLicenseNumber,
      dlExpiryDate: dlExpiryDate ?? this.dlExpiryDate,
      dlVerified: dlVerified ?? this.dlVerified,
      aadhaarMasked: aadhaarMasked ?? this.aadhaarMasked,
      aadhaarVerified: aadhaarVerified ?? this.aadhaarVerified,
      rcNumber: rcNumber ?? this.rcNumber,
      vehicleModel: vehicleModel ?? this.vehicleModel,
      rcVerified: rcVerified ?? this.rcVerified,
      insurancePolicyNumber: insurancePolicyNumber ?? this.insurancePolicyNumber,
      insuranceExpiryDate: insuranceExpiryDate ?? this.insuranceExpiryDate,
      insuranceVerified: insuranceVerified ?? this.insuranceVerified,
      backgroundCheckStatus: backgroundCheckStatus ?? this.backgroundCheckStatus,
      completedTripsCount: completedTripsCount ?? this.completedTripsCount,
      averageRating: averageRating ?? this.averageRating,
      trustScore: trustScore ?? this.trustScore,
      verificationBadge: verificationBadge ?? this.verificationBadge,
      verifiedAt: verifiedAt ?? this.verifiedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'driverId': driverId,
      'driverName': driverName,
      'drivingLicenseNumber': drivingLicenseNumber,
      'dlExpiryDate': dlExpiryDate?.toIso8601String(),
      'dlVerified': dlVerified,
      'aadhaarMasked': aadhaarMasked,
      'aadhaarVerified': aadhaarVerified,
      'rcNumber': rcNumber,
      'vehicleModel': vehicleModel,
      'rcVerified': rcVerified,
      'insurancePolicyNumber': insurancePolicyNumber,
      'insuranceExpiryDate': insuranceExpiryDate?.toIso8601String(),
      'insuranceVerified': insuranceVerified,
      'backgroundCheckStatus': backgroundCheckStatus,
      'completedTripsCount': completedTripsCount,
      'averageRating': averageRating,
      'trustScore': trustScore,
      'verificationBadge': verificationBadge,
      'verifiedAt': verifiedAt?.toIso8601String(),
    };
  }

  factory DriverCredentialsModel.fromMap(Map<String, dynamic> map) {
    return DriverCredentialsModel(
      driverId: map['driverId'] ?? '',
      driverName: map['driverName'] ?? '',
      drivingLicenseNumber: map['drivingLicenseNumber'] ?? '',
      dlExpiryDate: map['dlExpiryDate'] != null ? DateTime.parse(map['dlExpiryDate']) : null,
      dlVerified: map['dlVerified'] ?? false,
      aadhaarMasked: map['aadhaarMasked'] ?? '',
      aadhaarVerified: map['aadhaarVerified'] ?? false,
      rcNumber: map['rcNumber'] ?? '',
      vehicleModel: map['vehicleModel'] ?? '',
      rcVerified: map['rcVerified'] ?? false,
      insurancePolicyNumber: map['insurancePolicyNumber'] ?? '',
      insuranceExpiryDate: map['insuranceExpiryDate'] != null ? DateTime.parse(map['insuranceExpiryDate']) : null,
      insuranceVerified: map['insuranceVerified'] ?? false,
      backgroundCheckStatus: map['backgroundCheckStatus'] ?? 'unsubmitted',
      completedTripsCount: (map['completedTripsCount'] as num?)?.toInt() ?? 0,
      averageRating: (map['averageRating'] as num?)?.toDouble() ?? 5.0,
      trustScore: (map['trustScore'] as num?)?.toInt() ?? 0,
      verificationBadge: map['verificationBadge'] ?? 'unverified',
      verifiedAt: map['verifiedAt'] != null ? DateTime.parse(map['verifiedAt']) : null,
    );
  }
}
