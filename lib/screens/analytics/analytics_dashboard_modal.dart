import 'package:flutter/material.dart';
import '../../models/ride_model.dart';
import '../../models/booking_model.dart';
import '../../services/analytics_service.dart';
import '../../theme/app_theme.dart';

class AnalyticsDashboardModal extends StatelessWidget {
  final List<RideModel> rides;
  final List<BookingModel> bookings;
  final String userId;
  final String userName;
  final bool isDriver;

  const AnalyticsDashboardModal({
    super.key,
    required this.rides,
    required this.bookings,
    required this.userId,
    required this.userName,
    required this.isDriver,
  });

  static void show(
    BuildContext context, {
    required List<RideModel> rides,
    required List<BookingModel> bookings,
    required String userId,
    required String userName,
    required bool isDriver,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AnalyticsDashboardModal(
        rides: rides,
        bookings: bookings,
        userId: userId,
        userName: userName,
        isDriver: isDriver,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final analytics = AnalyticsService.calculateAnalytics(
      rides: rides,
      bookings: bookings,
      userId: userId,
      isDriver: isDriver,
    );

    return Container(
      height: MediaQuery.of(context).size.height * 0.90,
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
                    gradient: AppTheme.electricTealGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.analytics_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isDriver ? 'Driver Mobility & Earnings Analytics' : 'Passenger Eco & Savings Dashboard',
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
                      ),
                      Text(
                        '$userName • Verified Impact Portfolio',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppTheme.textSecondary),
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
          const Divider(height: 1),

          // Scrollable Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero Highlight Cards Row
                  Row(
                    children: [
                      Expanded(
                        child: _buildHeroCard(
                          title: 'Total Shared Travel',
                          value: '${analytics.totalDistanceKm.toStringAsFixed(0)} km',
                          subtitle: '${analytics.completedTrips} Trips Completed',
                          gradient: AppTheme.electricTealGradient,
                          icon: Icons.alt_route_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildHeroCard(
                          title: isDriver ? 'Total Earned' : 'Money Saved',
                          value: '₹${(isDriver ? analytics.totalEarnings : analytics.totalMoneySaved).toStringAsFixed(0)}',
                          subtitle: isDriver ? 'Fuel Cost Offset' : 'vs Solo Driving',
                          gradient: AppTheme.indigoGradient,
                          icon: Icons.savings_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Eco Impact Tile (Green Card)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF065F46), Color(0xFF047857), Color(0xFF059669)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF059669).withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.eco_rounded, color: Colors.white, size: 24),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CARBON REDUCTION IMPACT',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  Text(
                                    'Net Zero Campus Initiative',
                                    style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildEcoStat(
                              '${analytics.totalCo2SavedKg.toStringAsFixed(1)} kg',
                              'CO₂ Avoided',
                              Icons.cloud_off_rounded,
                            ),
                            Container(height: 36, width: 1, color: Colors.white24),
                            _buildEcoStat(
                              analytics.treesEquivalent.toStringAsFixed(1),
                              'Trees Planted Equiv.',
                              Icons.forest_rounded,
                            ),
                            Container(height: 36, width: 1, color: Colors.white24),
                            _buildEcoStat(
                              '${(analytics.totalDistanceKm * 0.08).toStringAsFixed(1)} L',
                              'Fuel Saved',
                              Icons.local_gas_station_rounded,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Top Frequent Corridors
                  const Text('Top Frequent Intercity Corridors:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  const SizedBox(height: 10),
                  if (analytics.topRoutes.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: const Center(
                        child: Text('Complete trips to unlock corridor frequency data.', style: TextStyle(color: AppTheme.textMuted)),
                      ),
                    )
                  else
                    ...analytics.topRoutes.map((entry) => _buildRouteBar(entry)),

                  const SizedBox(height: 20),

                  // Mobility Scorecard Breakdown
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
                        const Text('Mobility Scorecard:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                        const SizedBox(height: 12),
                        _buildScoreRow('Active / In-Progress Rides', '${analytics.activeTrips} rides'),
                        _buildScoreRow('All-Time Completed Carpools', '${analytics.completedTrips} rides'),
                        if (isDriver)
                          _buildScoreRow('Total Commuters Transported', '${analytics.totalPassengersServed} passengers'),
                        _buildScoreRow('Platform Eco Badge Level', analytics.totalCo2SavedKg > 50 ? 'Emerald Pioneer (Level 3)' : 'Green Commuter (Level 1)'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard({
    required String title,
    required String value,
    required String subtitle,
    required LinearGradient gradient,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: gradient.colors.first.withValues(alpha: 0.3),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white70, size: 20),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
          Text(subtitle, style: const TextStyle(fontSize: 10.5, color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildEcoStat(String value, String label, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 20),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildRouteBar(MapEntry<String, int> entry) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.navigation_rounded, size: 16, color: AppTheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              entry.key,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${entry.value} trip${entry.value > 1 ? "s" : ""}',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: AppTheme.primaryDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary)),
          Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
        ],
      ),
    );
  }
}
