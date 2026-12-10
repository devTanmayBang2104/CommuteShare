import 'package:flutter/material.dart';
import '../../models/ride_model.dart';
import '../../models/booking_model.dart';
import '../../services/fare_split_service.dart';
import '../../theme/app_theme.dart';

class FareSplitModal extends StatefulWidget {
  final RideModel ride;
  final BookingModel? booking;
  final String currentUserId;
  final String currentUserName;
  final FareSplitService fareSplitService;

  const FareSplitModal({
    super.key,
    required this.ride,
    this.booking,
    required this.currentUserId,
    required this.currentUserName,
    required this.fareSplitService,
  });

  static Future<void> show(
    BuildContext context, {
    required RideModel ride,
    BookingModel? booking,
    required String currentUserId,
    required String currentUserName,
    required FareSplitService fareSplitService,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FareSplitModal(
        ride: ride,
        booking: booking,
        currentUserId: currentUserId,
        currentUserName: currentUserName,
        fareSplitService: fareSplitService,
      ),
    );
  }

  @override
  State<FareSplitModal> createState() => _FareSplitModalState();
}

class _FareSplitModalState extends State<FareSplitModal> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _seats = 1;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _seats = widget.booking?.seatsBooked ?? 1;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final breakdown = FareSplitService.calculateSmartFare(
      ride: widget.ride,
      seatsRequested: _seats,
    );
    final ledger = widget.fareSplitService.getLedgerForUser(widget.currentUserId);

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 4.5,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.calculate_rounded, color: AppTheme.primaryDark, size: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Smart Fare & Payment Ledger',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Dynamic Pricing, Highway Fuel Index & Peer Settlements',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),

          // Tabs
          TabBar(
            controller: _tabController,
            labelColor: AppTheme.primaryDark,
            unselectedLabelColor: AppTheme.textMuted,
            indicatorColor: AppTheme.primary,
            indicatorWeight: 3,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            tabs: const [
              Tab(text: 'Fare Breakdown'),
              Tab(text: 'Payment Ledger'),
            ],
          ),

          // Tab views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildFareBreakdownTab(breakdown),
                _buildLedgerTab(ledger),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFareBreakdownTab(FareBreakdown b) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Total Fare Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppTheme.electricTealGradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppTheme.glowShadow,
            ),
            child: Column(
              children: [
                const Text(
                  'RECOMMENDED POOLED FARE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Colors.white70,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('₹', style: TextStyle(fontSize: 22, color: Colors.white, fontWeight: FontWeight.bold)),
                    Text(
                      b.totalFare.toStringAsFixed(0),
                      style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'for $_seats seat${_seats > 1 ? 's' : ''} • ₹${b.perSeatFare.toStringAsFixed(0)} / seat',
                  style: const TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Seat Selector if booking not fixed
          if (widget.booking == null) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Seats to Reserve:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                Row(
                  children: [1, 2, 3, 4].map((s) {
                    final selected = _seats == s;
                    return Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: InkWell(
                        onTap: () => setState(() => _seats = s),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: selected ? AppTheme.primary : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$s',
                            style: TextStyle(
                              color: selected ? Colors.white : AppTheme.textPrimary,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],

          // Cost Breakdown Matrix
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Transparent Pricing Formula:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 12),
                _buildFormulaRow('Route Distance', '${b.distanceKm.toStringAsFixed(1)} km'),
                _buildFormulaRow('Base Fuel & Highway Toll', '₹${b.baseFare.toStringAsFixed(1)}'),
                if (b.distanceSurcharge > 0)
                  _buildFormulaRow('Intercity Highway Factor', '₹${b.distanceSurcharge.toStringAsFixed(1)}'),
                _buildFormulaRow('Time Surge Index', '${b.peakHourMultiplier}x ${b.peakHourMultiplier > 1 ? '(Peak Traffic)' : '(Standard)'}'),
                _buildFormulaRow('Driver Published Price', '₹${(widget.ride.pricePerSeat * _seats).toStringAsFixed(0)}'),
                const Divider(height: 20),
                _buildFormulaRow('You Save vs Solo Driving', '₹${b.moneySavedVsSolo.toStringAsFixed(0)}', highlight: true),
                _buildFormulaRow('Carbon Footprint Offset', '${(b.co2SavedGrams / 1000).toStringAsFixed(2)} kg CO₂', highlight: true),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Action Button to Record Split
          ElevatedButton.icon(
            onPressed: () {
              if (widget.booking != null) {
                widget.fareSplitService.createFareSplit(
                  rideId: widget.ride.rideId,
                  booking: widget.booking!,
                  breakdown: b,
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Payment ledger entry created successfully!'),
                    backgroundColor: Color(0xFF0D9488),
                  ),
                );
                setState(() {});
                _tabController.animateTo(1);
              } else {
                Navigator.of(context).pop();
              }
            },
            icon: const Icon(Icons.receipt_long_rounded, size: 18),
            label: Text(widget.booking != null ? 'Record to Payment Ledger' : 'Confirm & Proceed'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLedgerTab(PaymentLedger ledger) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Balance Cards Row
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('You Owe', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF991B1B))),
                      const SizedBox(height: 4),
                      Text(
                        '₹${ledger.totalOwed.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFFDC2626)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('You Are Owed', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF166534))),
                      const SizedBox(height: 4),
                      Text(
                        '₹${ledger.totalOwing.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF16A34A)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Splits List
          const Text('Recent Ledger Splits:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 10),
          if (ledger.splits.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.border),
              ),
              child: const Center(
                child: Text('No payment entries recorded yet.', style: TextStyle(color: AppTheme.textMuted)),
              ),
            )
          else
            ...ledger.splits.map((s) {
              final isPayer = s.payerId == widget.currentUserId;
              final isSettled = s.status == 'settled';

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.border),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isSettled ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isSettled ? Icons.check_circle_rounded : Icons.pending_rounded,
                        size: 20,
                        color: isSettled ? const Color(0xFF059669) : const Color(0xFFD97706),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isPayer ? 'Paid to ${s.receiverName}' : 'Received from ${s.payerName}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '${s.seatsBooked} seat(s) • ${isSettled ? "Settled" : "Pending Settlement"}',
                            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${s.amount.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: isPayer ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                          ),
                        ),
                        if (!isSettled && isPayer)
                          TextButton(
                            onPressed: () async {
                              await widget.fareSplitService.settleFareSplit(s.splitId);
                              setState(() {});
                            },
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(50, 24),
                            ),
                            child: const Text('Mark Settled', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildFormulaRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
              color: highlight ? AppTheme.primaryDark : AppTheme.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: highlight ? AppTheme.primaryDark : AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
