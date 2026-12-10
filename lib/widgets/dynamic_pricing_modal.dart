import 'package:flutter/material.dart';
import '../models/pricing_optimization_models.dart';
import '../services/dynamic_pricing_service.dart';
import '../theme/app_theme.dart';

class DynamicPricingModal extends StatefulWidget {
  final String origin;
  final String destination;
  final double baseFare;

  const DynamicPricingModal({
    super.key,
    this.origin = 'Mumbai',
    this.destination = 'Pune',
    this.baseFare = 280.0,
  });

  @override
  State<DynamicPricingModal> createState() => _DynamicPricingModalState();
}

class _DynamicPricingModalState extends State<DynamicPricingModal> {
  final DynamicPricingService _pricingService = DynamicPricingService();

  late String _origin;
  late String _destination;
  String _vehicleType = 'electric';
  int _passengerCount = 3;
  bool _isRaining = false;
  bool _isHolidayWeekend = false;
  late DynamicPricingQuote _quote;

  @override
  void initState() {
    super.initState();
    _origin = widget.origin;
    _destination = widget.destination;
    _recalculate();
  }

  void _recalculate() {
    setState(() {
      _quote = _pricingService.generateQuote(
        baseFare: widget.baseFare,
        origin: _origin,
        destination: _destination,
        departureTime: DateTime.now(),
        vehicleType: _vehicleType,
        tripDistanceKm: 150.0,
        passengerCount: _passengerCount,
        isRaining: _isRaining,
        isHolidayWeekend: _isHolidayWeekend,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.currency_rupee_rounded, color: AppTheme.accent, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Dynamic Pricing & Fuel Optimizer', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('$_origin ➔ $_destination Corridor', style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    key: const ValueKey('close_dynamic_pricing_modal_btn'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(height: 24),

              Expanded(
                child: ListView(
                  children: [
                    // Dynamic Fare Hero
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppTheme.primaryGradient,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Fair Calculated Seat Fare', style: TextStyle(color: Colors.white70, fontSize: 13)),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '₹${_quote.totalFarePerSeat.toStringAsFixed(0)}',
                                    style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
                                  ),
                                  const Text(' / passenger', style: TextStyle(color: Colors.white70, fontSize: 13)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_quote.surgeMultiplier}x Surge: ${_quote.surgeReason}',
                                style: const TextStyle(color: Colors.white, fontSize: 11),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.eco_rounded, color: Color(0xFFC8E6C9), size: 24),
                                const SizedBox(height: 4),
                                Text(
                                  '${_quote.fuelOptimization.co2SavedVsSingleOccupancyKg} kg',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                                const Text('CO2 Saved', style: TextStyle(color: Colors.white70, fontSize: 10)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Inputs: Vehicle & Corridor conditions
                    const Text('Vehicle & Trip Simulation Parameters', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _vehicleType,
                            decoration: const InputDecoration(labelText: 'Powertrain Type', border: OutlineInputBorder(), isDense: true),
                            items: const [
                              DropdownMenuItem(value: 'electric', child: Text('Electric (EV)')),
                              DropdownMenuItem(value: 'petrol', child: Text('Petrol Car')),
                              DropdownMenuItem(value: 'diesel', child: Text('Diesel Sedan/SUV')),
                              DropdownMenuItem(value: 'cng', child: Text('CNG Economizer')),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                _vehicleType = val;
                                _recalculate();
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: _passengerCount,
                            decoration: const InputDecoration(labelText: 'Passenger Count', border: OutlineInputBorder(), isDense: true),
                            items: const [
                              DropdownMenuItem(value: 1, child: Text('1 Passenger')),
                              DropdownMenuItem(value: 2, child: Text('2 Passengers')),
                              DropdownMenuItem(value: 3, child: Text('3 Passengers')),
                              DropdownMenuItem(value: 4, child: Text('4 Passengers')),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                _passengerCount = val;
                                _recalculate();
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilterChip(
                            key: const ValueKey('surge_monsoon_chip'),
                            label: const Text('Monsoon Weather (+10%)'),
                            selected: _isRaining,
                            onSelected: (val) {
                              _isRaining = val;
                              _recalculate();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilterChip(
                            key: const ValueKey('surge_holiday_chip'),
                            label: const Text('Holiday Weekend (+35%)'),
                            selected: _isHolidayWeekend,
                            onSelected: (val) {
                              _isHolidayWeekend = val;
                              _recalculate();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // FASTag Toll Split Breakdown
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.toll, color: Colors.amber.shade900, size: 20),
                                  const SizedBox(width: 8),
                                  const Text('FASTag Electronic Toll Share', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                ],
                              ),
                              Text('Total: ₹${_quote.tollSplit.totalTollFeeInr}', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber.shade900)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text('Plazas: ${_quote.tollSplit.tollPlazaNames.join(' + ')}', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                          const SizedBox(height: 4),
                          Text(
                            'Shared equally across ${_passengerCount + 1} occupants (Driver + $_passengerCount passengers) = ₹${_quote.tollCostPerSeat} / seat',
                            style: TextStyle(fontSize: 12, color: Colors.amber.shade900, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Fuel Economy Breakdown
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.local_gas_station, color: Colors.blue.shade900, size: 20),
                                  const SizedBox(width: 8),
                                  const Text('Fuel Efficiency & Expense Recovery', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                ],
                              ),
                              Text('₹${_quote.fuelOptimization.totalFuelExpenseInr} Total', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade900)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Powertrain: ${_vehicleType.toUpperCase()} @ ${_quote.fuelOptimization.efficiencyKmPerUnit} km/unit (₹${_quote.fuelOptimization.fuelUnitRateInr}/unit)',
                            style: const TextStyle(fontSize: 12, color: Colors.black87),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Driver Cost Recovery: ₹${_quote.fuelOptimization.driverCostRecoveryInr} covered by passengers',
                            style: TextStyle(fontSize: 12, color: Colors.blue.shade900, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
