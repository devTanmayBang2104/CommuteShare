import 'dart:math';
import '../models/subscription_commute_models.dart';

class RecurringCommuteService {
  static final RecurringCommuteService _instance = RecurringCommuteService._internal();
  factory RecurringCommuteService() => _instance;
  RecurringCommuteService._internal();

  final List<CommuterPassModel> _passes = [];
  final List<SubscriptionPoolModel> _pools = [];

  List<CommuterPassModel> get allPasses => List.unmodifiable(_passes);
  List<SubscriptionPoolModel> get allPools => List.unmodifiable(_pools);

  void initializeMockPools() {
    if (_pools.isNotEmpty) return;

    _pools.addAll([
      SubscriptionPoolModel(
        poolId: 'pool_hinjewadi_express',
        poolName: 'Thane ➔ Hinjewadi IT Park Daily Pool',
        origin: 'Thane West',
        destination: 'Hinjewadi Phase 1, Pune',
        driverId: 'driver_tanmay',
        driverName: 'Tanmay Bange (Tata Nexon EV)',
        departureTime: '06:30 AM',
        operationalDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
        totalCapacity: 3,
        subscribedPassengerIds: ['usr_amit', 'usr_priya'],
        isFull: false,
      ),
      SubscriptionPoolModel(
        poolId: 'pool_dadar_magarpatta',
        poolName: 'Dadar ➔ Magarpatta Cybercity Daily Pool',
        origin: 'Dadar TT Circle, Mumbai',
        destination: 'Magarpatta City, Pune',
        driverId: 'driver_vikram',
        driverName: 'Vikram Deshmukh (Honda City)',
        departureTime: '07:15 AM',
        operationalDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
        totalCapacity: 3,
        subscribedPassengerIds: ['usr_sneha', 'usr_rohit', 'usr_neha'],
        isFull: true,
      ),
    ]);
  }

  /// Calculates pass pricing and discounts
  Map<String, dynamic> calculatePassPricing({
    required String passType,
    required double baseFarePerTrip,
  }) {
    int tripsCount = 10;
    double discount = 15.0; // %
    int validityDays = 14;

    switch (passType.toLowerCase()) {
      case 'monthly':
        tripsCount = 22;
        discount = 25.0;
        validityDays = 35;
        break;
      case 'quarterly':
        tripsCount = 66;
        discount = 35.0;
        validityDays = 100;
        break;
      case 'weekly':
      default:
        tripsCount = 10;
        discount = 15.0;
        validityDays = 14;
        break;
    }

    final grossPrice = baseFarePerTrip * tripsCount;
    final discountAmount = grossPrice * (discount / 100.0);
    final netPrice = grossPrice - discountAmount;

    return {
      'tripsCount': tripsCount,
      'discountPercent': discount,
      'grossPrice': grossPrice,
      'netPrice': netPrice.roundToDouble(),
      'validityDays': validityDays,
    };
  }

  /// Purchases a recurring commuter pass
  CommuterPassModel purchasePass({
    required String userId,
    required String userName,
    required String origin,
    required String destination,
    required String preferredTime,
    required String passType,
    required double baseFarePerTrip,
    List<String> recurringDays = const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
  }) {
    final pricing = calculatePassPricing(
      passType: passType,
      baseFarePerTrip: baseFarePerTrip,
    );

    final pass = CommuterPassModel(
      passId: 'pass_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(999)}',
      userId: userId,
      userName: userName,
      routeOrigin: origin,
      routeDestination: destination,
      preferredTime: preferredTime,
      recurringDays: recurringDays,
      passType: passType,
      basePricePerTripInr: baseFarePerTrip,
      discountPercent: (pricing['discountPercent'] as num).toDouble(),
      totalPassPriceInr: (pricing['netPrice'] as num).toDouble(),
      totalRidesAllocated: (pricing['tripsCount'] as num).toInt(),
      ridesCompleted: 0,
      validFrom: DateTime.now(),
      validUntil: DateTime.now().add(Duration(days: (pricing['validityDays'] as num).toInt())),
      status: 'active',
      blackoutDates: [],
    );

    _passes.insert(0, pass);
    return pass;
  }

  /// Deducts a ride trip when boarding a commuter vehicle
  CommuterPassModel? checkInTrip(String passId) {
    final idx = _passes.indexWhere((p) => p.passId == passId);
    if (idx == -1) return null;

    final current = _passes[idx];
    if (current.remainingRides <= 0 || current.status != 'active') {
      return current;
    }

    final updatedCompleted = current.ridesCompleted + 1;
    final updated = current.copyWith(
      ridesCompleted: updatedCompleted,
      status: updatedCompleted >= current.totalRidesAllocated ? 'expired' : 'active',
    );

    _passes[idx] = updated;
    return updated;
  }

  /// Adds a vacation/blackout date and extends pass validity by 1 day per blackout date
  CommuterPassModel? addBlackoutDate(String passId, String dateIso) {
    final idx = _passes.indexWhere((p) => p.passId == passId);
    if (idx == -1) return null;

    final current = _passes[idx];
    if (current.blackoutDates.contains(dateIso)) return current;

    final updatedBlackout = List<String>.from(current.blackoutDates)..add(dateIso);
    final extendedUntil = current.validUntil.add(const Duration(days: 1));

    final updated = current.copyWith(
      blackoutDates: updatedBlackout,
      validUntil: extendedUntil,
    );

    _passes[idx] = updated;
    return updated;
  }

  /// Gets passes for a user
  List<CommuterPassModel> getUserPasses(String userId) {
    return _passes.where((p) => p.userId == userId).toList();
  }
}
