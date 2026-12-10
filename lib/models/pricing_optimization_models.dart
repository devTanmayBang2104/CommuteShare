/// Model representing vehicle fuel parameters and environmental efficiency
class FuelOptimizationModel {
  final String vehicleType; // 'electric', 'petrol', 'diesel', 'cng'
  final double efficiencyKmPerUnit; // km/kWh for EV, km/L for petrol/diesel, km/kg for CNG
  final double fuelUnitRateInr; // ₹ per unit (kWh, L, kg)
  final double tripDistanceKm;
  final double totalFuelExpenseInr;
  final double driverCostRecoveryInr;
  final double co2EmittedKg;
  final double co2SavedVsSingleOccupancyKg;

  const FuelOptimizationModel({
    required this.vehicleType,
    required this.efficiencyKmPerUnit,
    required this.fuelUnitRateInr,
    required this.tripDistanceKm,
    required this.totalFuelExpenseInr,
    required this.driverCostRecoveryInr,
    required this.co2EmittedKg,
    required this.co2SavedVsSingleOccupancyKg,
  });

  Map<String, dynamic> toMap() {
    return {
      'vehicleType': vehicleType,
      'efficiencyKmPerUnit': efficiencyKmPerUnit,
      'fuelUnitRateInr': fuelUnitRateInr,
      'tripDistanceKm': tripDistanceKm,
      'totalFuelExpenseInr': totalFuelExpenseInr,
      'driverCostRecoveryInr': driverCostRecoveryInr,
      'co2EmittedKg': co2EmittedKg,
      'co2SavedVsSingleOccupancyKg': co2SavedVsSingleOccupancyKg,
    };
  }

  factory FuelOptimizationModel.fromMap(Map<String, dynamic> map) {
    return FuelOptimizationModel(
      vehicleType: map['vehicleType'] ?? 'electric',
      efficiencyKmPerUnit: (map['efficiencyKmPerUnit'] as num?)?.toDouble() ?? 7.0,
      fuelUnitRateInr: (map['fuelUnitRateInr'] as num?)?.toDouble() ?? 9.5,
      tripDistanceKm: (map['tripDistanceKm'] as num?)?.toDouble() ?? 150.0,
      totalFuelExpenseInr: (map['totalFuelExpenseInr'] as num?)?.toDouble() ?? 0.0,
      driverCostRecoveryInr: (map['driverCostRecoveryInr'] as num?)?.toDouble() ?? 0.0,
      co2EmittedKg: (map['co2EmittedKg'] as num?)?.toDouble() ?? 0.0,
      co2SavedVsSingleOccupancyKg: (map['co2SavedVsSingleOccupancyKg'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

/// Model representing FASTag / highway electronic toll splitting
class TollSplitModel {
  final String corridorId;
  final String corridorName;
  final List<String> tollPlazaNames;
  final double totalTollFeeInr;
  final int totalPassengers;
  final double tollContributionPerSeatInr;
  final bool fastagDiscountApplied;

  const TollSplitModel({
    required this.corridorId,
    required this.corridorName,
    required this.tollPlazaNames,
    required this.totalTollFeeInr,
    required this.totalPassengers,
    required this.tollContributionPerSeatInr,
    this.fastagDiscountApplied = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'corridorId': corridorId,
      'corridorName': corridorName,
      'tollPlazaNames': tollPlazaNames,
      'totalTollFeeInr': totalTollFeeInr,
      'totalPassengers': totalPassengers,
      'tollContributionPerSeatInr': tollContributionPerSeatInr,
      'fastagDiscountApplied': fastagDiscountApplied,
    };
  }

  factory TollSplitModel.fromMap(Map<String, dynamic> map) {
    return TollSplitModel(
      corridorId: map['corridorId'] ?? '',
      corridorName: map['corridorName'] ?? '',
      tollPlazaNames: List<String>.from(map['tollPlazaNames'] ?? []),
      totalTollFeeInr: (map['totalTollFeeInr'] as num?)?.toDouble() ?? 0.0,
      totalPassengers: (map['totalPassengers'] as num?)?.toInt() ?? 1,
      tollContributionPerSeatInr: (map['tollContributionPerSeatInr'] as num?)?.toDouble() ?? 0.0,
      fastagDiscountApplied: map['fastagDiscountApplied'] ?? true,
    );
  }
}

/// Dynamic Surge Pricing Quote combining base fare, rush surge, fuel offset, and toll share
class DynamicPricingQuote {
  final double baseFare;
  final double surgeMultiplier; // e.g. 1.0 (standard) to 1.45 (rush/monsoon/festive)
  final String surgeReason;
  final double fuelCostPerSeat;
  final double tollCostPerSeat;
  final double totalFarePerSeat;
  final FuelOptimizationModel fuelOptimization;
  final TollSplitModel tollSplit;

  const DynamicPricingQuote({
    required this.baseFare,
    required this.surgeMultiplier,
    required this.surgeReason,
    required this.fuelCostPerSeat,
    required this.tollCostPerSeat,
    required this.totalFarePerSeat,
    required this.fuelOptimization,
    required this.tollSplit,
  });

  Map<String, dynamic> toMap() {
    return {
      'baseFare': baseFare,
      'surgeMultiplier': surgeMultiplier,
      'surgeReason': surgeReason,
      'fuelCostPerSeat': fuelCostPerSeat,
      'tollCostPerSeat': tollCostPerSeat,
      'totalFarePerSeat': totalFarePerSeat,
      'fuelOptimization': fuelOptimization.toMap(),
      'tollSplit': tollSplit.toMap(),
    };
  }
}
