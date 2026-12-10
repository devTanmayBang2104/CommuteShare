import 'package:flutter/material.dart';
import '../services/recurring_commute_service.dart';
import '../theme/app_theme.dart';

class CommuterPassModal extends StatefulWidget {
  final String userId;
  final String userName;

  const CommuterPassModal({
    super.key,
    this.userId = 'usr_current_passenger',
    this.userName = 'Tanmay Bange',
  });

  @override
  State<CommuterPassModal> createState() => _CommuterPassModalState();
}

class _CommuterPassModalState extends State<CommuterPassModal> {
  final RecurringCommuteService _commuteService = RecurringCommuteService();
  String _selectedPassType = 'monthly';
  final String _origin = 'Thane West';
  final String _destination = 'Hinjewadi Phase 1, Pune';
  final double _baseFare = 260.0;
  String? _actionFeedback;

  @override
  void initState() {
    super.initState();
    _commuteService.initializeMockPools();
    if (_commuteService.getUserPasses(widget.userId).isEmpty) {
      // Seed an active monthly pass for demonstration
      _commuteService.purchasePass(
        userId: widget.userId,
        userName: widget.userName,
        origin: _origin,
        destination: _destination,
        preferredTime: '07:30 AM',
        passType: 'monthly',
        baseFarePerTrip: _baseFare,
      );
    }
  }

  void _handleBuyPass() {
    final pass = _commuteService.purchasePass(
      userId: widget.userId,
      userName: widget.userName,
      origin: _origin,
      destination: _destination,
      preferredTime: '07:30 AM',
      passType: _selectedPassType,
      baseFarePerTrip: _baseFare,
    );
    setState(() {
      _actionFeedback = 'Purchased ${_selectedPassType.toUpperCase()} pass (${pass.totalRidesAllocated} rides) successfully!';
    });
  }

  void _handleCheckIn(String passId) {
    final updated = _commuteService.checkInTrip(passId);
    setState(() {
      _actionFeedback = 'Boarding check-in verified! ${updated?.remainingRides} rides remaining.';
    });
  }

  void _handleAddBlackout(String passId) {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final updated = _commuteService.addBlackoutDate(passId, today);
    setState(() {
      _actionFeedback = 'Leave date recorded ($today). Pass expiry extended to ${updated?.validUntil.toLocal().toString().substring(0, 10)}.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final userPasses = _commuteService.getUserPasses(widget.userId);
    final pricing = _commuteService.calculatePassPricing(passType: _selectedPassType, baseFarePerTrip: _baseFare);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 740),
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
                          color: const Color(0xFF00897B).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.confirmation_num_rounded, color: Color(0xFF00897B), size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Recurring Commuter Pass & Pools', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('Guaranteed Daily Seat with Verified Drivers', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    key: const ValueKey('close_commuter_pass_modal_btn'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(height: 24),

              Expanded(
                child: ListView(
                  children: [
                    if (_actionFeedback != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F2F1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF80CBC4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_outline, color: Color(0xFF00796B), size: 18),
                            const SizedBox(width: 8),
                            Expanded(child: Text(_actionFeedback!, style: const TextStyle(color: Color(0xFF004D40), fontSize: 12))),
                          ],
                        ),
                      ),

                    // Active Passes Section
                    const Text('My Active Commuter Passes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    if (userPasses.isEmpty)
                      const Text('No active passes currently.', style: TextStyle(color: Colors.grey, fontSize: 13))
                    else
                      ...userPasses.map((pass) => Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [const Color(0xFF00897B), const Color(0xFF00695C)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${pass.passType.toUpperCase()} PASS (${pass.remainingRides} rides left)',
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        pass.status.toUpperCase(),
                                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '${pass.routeOrigin} ➔ ${pass.routeDestination}',
                                  style: const TextStyle(color: Colors.white, fontSize: 13),
                                ),
                                Text(
                                  'Preferred: ${pass.preferredTime} • Days: ${pass.recurringDays.join(", ")}',
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Valid till ${pass.validUntil.toLocal().toString().substring(0, 10)}',
                                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                                    ),
                                    Row(
                                      children: [
                                        OutlinedButton(
                                          key: ValueKey('pass_blackout_btn_${pass.passId}'),
                                          onPressed: () => _handleAddBlackout(pass.passId),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            side: const BorderSide(color: Colors.white70),
                                          ),
                                          child: const Text('Add Leave (+1d)', style: TextStyle(fontSize: 11)),
                                        ),
                                        const SizedBox(width: 8),
                                        ElevatedButton(
                                          key: ValueKey('pass_checkin_btn_${pass.passId}'),
                                          onPressed: () => _handleCheckIn(pass.passId),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.white,
                                            foregroundColor: const Color(0xFF00695C),
                                          ),
                                          child: const Text('Boarding Check-In', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          )),
                    const SizedBox(height: 16),

                    // Subscription Plan Selection
                    const Text('Subscribe to a New Commuter Pass', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _tierOption('Weekly (10 Trips)', 'weekly', '15% Off'),
                        const SizedBox(width: 8),
                        _tierOption('Monthly (22 Trips)', 'monthly', '25% Off'),
                        const SizedBox(width: 8),
                        _tierOption('Quarterly (66 Trips)', 'quarterly', '35% Off'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '₹${pricing['netPrice']} Total (₹${(pricing['netPrice'] / pricing['tripsCount']).round()} / trip)',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF004D40)),
                              ),
                              Text(
                                'Saves ₹${(pricing['grossPrice'] - pricing['netPrice']).round()} with ${pricing['discountPercent']}% subscription discount',
                                style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                          ElevatedButton.icon(
                            key: const ValueKey('buy_commuter_pass_btn'),
                            onPressed: _handleBuyPass,
                            icon: const Icon(Icons.flash_on, size: 16),
                            label: const Text('Subscribe Now'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF00897B),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Corporate Pool Matching
                    const Text('Available Scheduled Commuter Pools', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    ..._commuteService.allPools.map((pool) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(pool.poolName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  const SizedBox(height: 2),
                                  Text('Driver: ${pool.driverName} • ${pool.departureTime}', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                                ],
                              ),
                              Chip(
                                label: Text(pool.isFull ? 'POOL FULL' : '${pool.subscribedPassengerIds.length}/${pool.totalCapacity} RIDERS', style: const TextStyle(fontSize: 10)),
                                backgroundColor: pool.isFull ? Colors.grey.shade200 : const Color(0xFFE8F5E9),
                                labelStyle: TextStyle(color: pool.isFull ? Colors.grey : const Color(0xFF2E7D32)),
                              ),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tierOption(String label, String value, String badge) {
    final isSelected = _selectedPassType == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedPassType = value),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFE0F2F1) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSelected ? const Color(0xFF00897B) : AppTheme.border, width: isSelected ? 2 : 1),
          ),
          child: Column(
            children: [
              Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isSelected ? const Color(0xFF004D40) : Colors.black87), textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF00897B) : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(badge, style: TextStyle(fontSize: 9, color: isSelected ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
