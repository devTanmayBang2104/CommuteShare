import 'dart:math';
import '../models/pricing_optimization_models.dart';

class DynamicPricingService {
  static final DynamicPricingService _instance = DynamicPricingService._internal();
  factory DynamicPricingService() => _instance;
  DynamicPricingService._internal();

  /// Known regional corridor toll charges (FASTag 2026 rates)
  static const Map<String, double> corridorTolls = {
    'mumbai_pune': 320.0, // Khalapur (₹240) + Talegaon (₹80)
    'pune_mumbai': 320.0,
    'mumbai_nashik': 190.0, // Padgha + Ghoti
    'nashik_mumbai': 190.0,
    'pune_latur': 165.0, // Patas + Indapur
    'latur_pune': 165.0,
  };

  /// Calculates real-time surge multiplier and justification
  Map<String, dynamic> calculateSurgeMultiplier({
    required DateTime departureTime,
    bool isRaining = false,
    bool isHolidayWeekend = false,
  }) {
    double multiplier = 1.0;
    String reason = 'Standard Pricing';

    final hour = departureTime.hour;
    final weekday = departureTime.weekday; // 1 = Monday, 5 = Friday, 7 = Sunday

    // Rush hour window: 07:00 - 10:00 & 17:00 - 21:00
    final isMorningRush = hour >= 7 && hour <= 10;
    final isEveningRush = hour >= 17 && hour <= 21;

    // Weekend corridor peak: Friday evening (ex-Mumbai) & Sunday evening (ex-Pune)
    final isWeekendPeak = (weekday == DateTime.friday && hour >= 16) ||
        (weekday == DateTime.sunday && hour >= 15);

    if (isHolidayWeekend) {
      multiplier += 0.35;
      reason = 'Festival & Holiday Extended Weekend Surge';
    } else if (isWeekendPeak) {
      multiplier += 0.25;
      reason = 'Intercity Weekend Expressway Peak Demand';
    } else if (isMorningRush || isEveningRush) {
      multiplier += 0.15;
      reason = 'Peak Commute Rush Hours';
    }

    if (isRaining) {
      multiplier += 0.10;
      reason += ' + Monsoon Ghat Advisory Surcharge';
    }

    // Clamp multiplier between 1.0 and 1.60
    multiplier = min(1.60, max(1.0, multiplier));
    multiplier = double.parse(multiplier.toStringAsFixed(2));

    return {
      'multiplier': multiplier,
      'reason': reason,
    };
  }

  /// Calculates fuel economics & environmental footprint
  FuelOptimizationModel calculateFuelOptimization({
    required String vehicleType,
    required double tripDistanceKm,
    required int passengerCount,
  }) {
    double efficiencyKmPerUnit = 7.0;
    double unitRateInr = 10.0;
    double co2PerUnitKg = 0.0; // EV tailpipe is 0

    switch (vehicleType.toLowerCase()) {
      case 'electric':
      case 'ev':
        efficiencyKmPerUnit = 7.0; // 7 km / kWh
        unitRateInr = 9.50; // ₹9.50 / kWh
        co2PerUnitKg = 0.42; // Grid average lifecycle CO2
        break;
      case 'diesel':
        efficiencyKmPerUnit = 18.0; // 18 km / L
        unitRateInr = 92.50; // ₹92.50 / L
        co2PerUnitKg = 2.68; // kg CO2 / L diesel
        break;
      case 'cng':
        efficiencyKmPerUnit = 22.0; // 22 km / kg
        unitRateInr = 86.00; // ₹86.00 / kg
        co2PerUnitKg = 2.15; // kg CO2 / kg CNG
        break;
      case 'petrol':
      default:
        efficiencyKmPerUnit = 15.0; // 15 km / L
        unitRateInr = 104.20; // ₹104.20 / L
        co2PerUnitKg = 2.31; // kg CO2 / L petrol
        break;
    }

    final totalUnitsUsed = tripDistanceKm / efficiencyKmPerUnit;
    final totalFuelExpense = totalUnitsUsed * unitRateInr;

    // Driver cost recovery: split fuel among total vehicle occupants (driver + passengers)
    final totalOccupants = max(1, passengerCount + 1);
    final driverCostRecovery = (totalFuelExpense / totalOccupants) * passengerCount;

    final tripCo2Emitted = totalUnitsUsed * co2PerUnitKg;
    // Single occupancy baseline comparison: Petrol car driving solo
    final soloCo2Emitted = (tripDistanceKm / 15.0) * 2.31;
    final co2Saved = max(0.0, (soloCo2Emitted * totalOccupants) - tripCo2Emitted);

    return FuelOptimizationModel(
      vehicleType: vehicleType,
      efficiencyKmPerUnit: double.parse(efficiencyKmPerUnit.toStringAsFixed(1)),
      fuelUnitRateInr: double.parse(unitRateInr.toStringAsFixed(2)),
      tripDistanceKm: tripDistanceKm,
      totalFuelExpenseInr: double.parse(totalFuelExpense.toStringAsFixed(1)),
      driverCostRecoveryInr: double.parse(driverCostRecovery.toStringAsFixed(1)),
      co2EmittedKg: double.parse(tripCo2Emitted.toStringAsFixed(2)),
      co2SavedVsSingleOccupancyKg: double.parse(co2Saved.toStringAsFixed(2)),
    );
  }

  /// Calculates Toll Split among passengers
  TollSplitModel calculateTollSplit({
    required String origin,
    required String destination,
    required int passengerCount,
  }) {
    final routeKey = '${origin.toLowerCase().trim()}_${destination.toLowerCase().trim()}';
    double toll = 0.0;
    List<String> plazas = [];
    String corridor = '$origin ➔ $destination';

    if (routeKey.contains('mumbai') && routeKey.contains('pune')) {
      toll = corridorTolls['mumbai_pune']!;
      plazas = ['Khalapur Toll Plaza (₹240)', 'Talegaon Toll Plaza (₹80)'];
    } else if (routeKey.contains('mumbai') && routeKey.contains('nashik')) {
      toll = corridorTolls['mumbai_nashik']!;
      plazas = ['Padgha Toll Plaza (₹110)', 'Ghoti Toll Plaza (₹80)'];
    } else if (routeKey.contains('pune') && routeKey.contains('latur')) {
      toll = corridorTolls['pune_latur']!;
      plazas = ['Patas Toll Plaza (₹90)', 'Indapur Toll Plaza (₹75)'];
    } else {
      toll = 120.0;
      plazas = ['Express Highway Toll Barrier (₹120)'];
    }

    final totalOccupants = max(1, passengerCount + 1);
    final tollPerSeat = toll / totalOccupants;

    return TollSplitModel(
      corridorId: routeKey,
      corridorName: corridor,
      tollPlazaNames: plazas,
      totalTollFeeInr: toll,
      totalPassengers: passengerCount,
      tollContributionPerSeatInr: double.parse(tollPerSeat.toStringAsFixed(1)),
      fastagDiscountApplied: true,
    );
  }

  /// Generates a comprehensive dynamic pricing quote
  DynamicPricingQuote generateQuote({
    required double baseFare,
    required String origin,
    required String destination,
    required DateTime departureTime,
    String vehicleType = 'electric',
    double tripDistanceKm = 150.0,
    int passengerCount = 3,
    bool isRaining = false,
    bool isHolidayWeekend = false,
  }) {
    final surge = calculateSurgeMultiplier(
      departureTime: departureTime,
      isRaining: isRaining,
      isHolidayWeekend: isHolidayWeekend,
    );

    final multiplier = (surge['multiplier'] as num).toDouble();
    final reason = surge['reason'] as String;

    final fuelOpt = calculateFuelOptimization(
      vehicleType: vehicleType,
      tripDistanceKm: tripDistanceKm,
      passengerCount: passengerCount,
    );

    final toll = calculateTollSplit(
      origin: origin,
      destination: destination,
      passengerCount: passengerCount,
    );

    final totalOccupants = max(1, passengerCount + 1);
    final fuelPerSeat = fuelOpt.totalFuelExpenseInr / totalOccupants;
    final tollPerSeat = toll.tollContributionPerSeatInr;

    // Final fair fare = (Base fare * Surge multiplier) + Fair toll share
    final totalFare = (baseFare * multiplier) + (tollPerSeat * 0.5);

    return DynamicPricingQuote(
      baseFare: baseFare,
      surgeMultiplier: multiplier,
      surgeReason: reason,
      fuelCostPerSeat: double.parse(fuelPerSeat.toStringAsFixed(1)),
      tollCostPerSeat: double.parse(tollPerSeat.toStringAsFixed(1)),
      totalFarePerSeat: double.parse(totalFare.roundToDouble().toStringAsFixed(0)),
      fuelOptimization: fuelOpt,
      tollSplit: toll,
    );
  }
}
