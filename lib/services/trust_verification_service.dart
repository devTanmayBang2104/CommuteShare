import 'dart:math';
import '../models/verification_models.dart';

class TrustVerificationService {
  static final TrustVerificationService _instance = TrustVerificationService._internal();
  factory TrustVerificationService() => _instance;
  TrustVerificationService._internal();

  final Map<String, DriverCredentialsModel> _credentialsDb = {};

  /// Validate Indian Driving License Format (e.g. MH1220190012345 or DL-1420110012345)
  bool validateDlFormat(String dlNumber) {
    final cleaned = dlNumber.replaceAll(RegExp(r'[\s\-]'), '').toUpperCase();
    final regex = RegExp(r'^[A-Z]{2}[0-9]{13,14}$');
    return regex.hasMatch(cleaned);
  }

  /// Validate Indian Vehicle Registration Certificate Number (e.g. MH12AB1234)
  bool validateRcFormat(String rcNumber) {
    final cleaned = rcNumber.replaceAll(RegExp(r'[\s\-]'), '').toUpperCase();
    final regex = RegExp(r'^[A-Z]{2}[0-9]{1,2}[A-Z]{1,3}[0-9]{4}$');
    return regex.hasMatch(cleaned);
  }

  /// Validate Masked Aadhaar (e.g. XXXX-XXXX-1234)
  bool validateAadhaarFormat(String aadhaar) {
    final cleaned = aadhaar.trim().toUpperCase();
    final regex = RegExp(r'^(XXXX\-XXXX\-[0-9]{4}|[0-9]{12})$');
    return regex.hasMatch(cleaned);
  }

  /// Calculate Trust Score (0-100) and Verification Badge
  DriverCredentialsModel computeTrustScore(DriverCredentialsModel creds) {
    int score = 0;

    // 1. Driving License Verification (25 points)
    if (creds.dlVerified && creds.dlExpiryDate != null && creds.dlExpiryDate!.isAfter(DateTime.now())) {
      score += 25;
    }

    // 2. Vehicle RC Verification (20 points)
    if (creds.rcVerified) {
      score += 20;
    }

    // 3. Active Vehicle Insurance (15 points)
    if (creds.insuranceVerified && creds.insuranceExpiryDate != null && creds.insuranceExpiryDate!.isAfter(DateTime.now())) {
      score += 15;
    }

    // 4. Aadhaar KYC Verification (15 points)
    if (creds.aadhaarVerified) {
      score += 15;
    }

    // 5. Police Background Check (15 points)
    if (creds.backgroundCheckStatus == 'cleared') {
      score += 15;
    }

    // 6. Experience & Rating Bonus (up to 10 points)
    if (creds.completedTripsCount >= 5 && creds.averageRating >= 4.5) {
      score += 10;
    } else if (creds.completedTripsCount >= 1) {
      score += 5;
    }

    score = min(100, max(0, score));

    String badge = 'unverified';
    if (score >= 90) {
      badge = 'platinum';
    } else if (score >= 70) {
      badge = 'gold';
    } else if (score >= 50) {
      badge = 'silver';
    }

    return creds.copyWith(
      trustScore: score,
      verificationBadge: badge,
      verifiedAt: score >= 50 ? DateTime.now() : null,
    );
  }

  /// Submit driver credentials for simulated format validation (demo pipeline;
  /// does not query live RTO, UIDAI, or police background APIs).
  Future<DriverCredentialsModel> submitVerification({
    required String driverId,
    required String driverName,
    required String dlNumber,
    required DateTime dlExpiry,
    required String aadhaarNumber,
    required String rcNumber,
    required String vehicleModel,
    required String insurancePolicy,
    required DateTime insuranceExpiry,
    int tripsCount = 12,
    double rating = 4.9,
  }) async {
    // Simulated KYC format-validation pipeline (no external government/police network calls)
    final bool dlValid = validateDlFormat(dlNumber);
    final bool rcValid = validateRcFormat(rcNumber);
    final bool aadhaarValid = validateAadhaarFormat(aadhaarNumber);
    final bool insuranceValid = insuranceExpiry.isAfter(DateTime.now());

    final raw = DriverCredentialsModel(
      driverId: driverId,
      driverName: driverName,
      drivingLicenseNumber: dlNumber.toUpperCase().trim(),
      dlExpiryDate: dlExpiry,
      dlVerified: dlValid,
      aadhaarMasked: aadhaarValid ? '●●●● Verified & Vault Encrypted' : 'Unverified',
      aadhaarVerified: aadhaarValid,
      rcNumber: rcNumber.toUpperCase().trim(),
      vehicleModel: vehicleModel,
      rcVerified: rcValid,
      insurancePolicyNumber: insurancePolicy.toUpperCase().trim(),
      insuranceExpiryDate: insuranceExpiry,
      insuranceVerified: insuranceValid,
      backgroundCheckStatus: (dlValid && rcValid && aadhaarValid) ? 'cleared' : 'pending',
      completedTripsCount: tripsCount,
      averageRating: rating,
    );

    final verified = computeTrustScore(raw);
    _credentialsDb[driverId] = verified;
    return verified;
  }

  /// Retrieves credentials for a driver, seeding a default certified profile if new
  DriverCredentialsModel getDriverCredentials(String driverId, {String driverName = 'Tanmay Bange'}) {
    if (_credentialsDb.containsKey(driverId)) {
      return _credentialsDb[driverId]!;
    }

    // Baseline verified driver credentials for CommuteShare drivers
    final defaultCreds = DriverCredentialsModel(
      driverId: driverId,
      driverName: driverName,
      drivingLicenseNumber: 'MH1420190089211',
      dlExpiryDate: DateTime.now().add(const Duration(days: 730)),
      dlVerified: true,
      aadhaarMasked: '●●●● Verified & Vault Encrypted',
      aadhaarVerified: true,
      rcNumber: 'MH12RN4420',
      vehicleModel: 'Tata Nexon EV Max',
      rcVerified: true,
      insurancePolicyNumber: 'BAJAJ-ALLIANZ-889921',
      insuranceExpiryDate: DateTime.now().add(const Duration(days: 300)),
      insuranceVerified: true,
      backgroundCheckStatus: 'cleared',
      completedTripsCount: 48,
      averageRating: 4.95,
      trustScore: 95,
      verificationBadge: 'platinum',
      verifiedAt: DateTime.now().subtract(const Duration(days: 90)),
    );

    _credentialsDb[driverId] = defaultCreds;
    return defaultCreds;
  }
}
