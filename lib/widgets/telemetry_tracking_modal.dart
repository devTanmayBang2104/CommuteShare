import 'package:flutter/material.dart';
import '../models/telemetry_models.dart';
import '../services/telemetry_service.dart';
import '../theme/app_theme.dart';

class TelemetryTrackingModal extends StatefulWidget {
  final String rideId;
  final String driverName;

  const TelemetryTrackingModal({
    super.key,
    this.rideId = 'ride_mumbai_pune_express',
    this.driverName = 'Tanmay Bange (Tata Nexon EV)',
  });

  @override
  State<TelemetryTrackingModal> createState() => _TelemetryTrackingModalState();
}

class _TelemetryTrackingModalState extends State<TelemetryTrackingModal> {
  final TelemetryService _telemetryService = TelemetryService();
  late TripTelemetryModel _telemetry;

  @override
  void initState() {
    super.initState();
    _telemetry = _telemetryService.getLatestTelemetry(widget.rideId)!;
  }

  void _simulateGpsTick(double lat, double lon, double speed, String label) {
    setState(() {
      _telemetry = _telemetryService.recordTelemetry(
        rideId: widget.rideId,
        driverId: 'driver_tanmay',
        latitude: lat,
        longitude: lon,
        speedKmH: speed,
        heading: 125.0,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final alerts = _telemetryService.allAlerts.where((a) => a.rideId == widget.rideId).toList();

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
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.satellite_alt_rounded, color: AppTheme.primary, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Live Telemetry & Geofence Monitor',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            widget.driverName,
                            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    key: const ValueKey('close_telemetry_modal_btn'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(height: 24),

              Expanded(
                child: ListView(
                  children: [
                    // Metrics Cards
                    Row(
                      children: [
                        _metricCard(
                          title: 'Speed',
                          value: '${_telemetry.speedKmH.toStringAsFixed(0)} km/h',
                          subtitle: _telemetry.speedKmH > 100 ? 'Expressway Peak' : 'Optimal Cruising',
                          icon: Icons.speed,
                          color: _telemetry.speedKmH > 100 ? Colors.amber.shade800 : AppTheme.primary,
                        ),
                        const SizedBox(width: 12),
                        _metricCard(
                          title: 'ETA Remaining',
                          value: '${_telemetry.etaMinutesRemaining} mins',
                          subtitle: '${_telemetry.distanceRemainingKm} km remaining',
                          icon: Icons.timer_outlined,
                          color: AppTheme.success,
                        ),
                        const SizedBox(width: 12),
                        _metricCard(
                          title: 'Current Milestone',
                          value: _telemetry.currentMilestone,
                          subtitle: 'Route Corridor Safe',
                          icon: Icons.place,
                          color: AppTheme.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Milestone Corridor Visualizer
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Mumbai-Pune Expressway Corridor',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              Chip(
                                label: Text('Active Corridor Geofence (3.5km buffer)', style: TextStyle(fontSize: 11)),
                                backgroundColor: Color(0xFFE8F5E9),
                                labelStyle: TextStyle(color: Color(0xFF2E7D32)),
                                padding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: (_telemetry.distanceCoveredKm / 150.0).clamp(0.0, 1.0),
                            backgroundColor: Colors.grey.shade300,
                            valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primary),
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Dadar (${_telemetry.distanceCoveredKm} km covered)', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                              Text('Shivajinagar, Pune (150 km)', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Interactive Simulation Controls
                    const Text('Simulate Vehicle GPS Pings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          key: const ValueKey('sim_gps_khalapur_btn'),
                          onPressed: () => _simulateGpsTick(18.8350, 73.2850, 92.0, 'Khalapur Toll'),
                          icon: const Icon(Icons.check_circle_outline, size: 16),
                          label: const Text('Pass Khalapur Toll (On Corridor)'),
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary, foregroundColor: Colors.white),
                        ),
                        ElevatedButton.icon(
                          key: const ValueKey('sim_gps_lonavala_btn'),
                          onPressed: () => _simulateGpsTick(18.7557, 73.4091, 75.0, 'Lonavala Ghat'),
                          icon: const Icon(Icons.terrain, size: 16),
                          label: const Text('Lonavala Ghat Pass'),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, foregroundColor: Colors.white),
                        ),
                        ElevatedButton.icon(
                          key: const ValueKey('sim_gps_deviation_btn'),
                          onPressed: () => _simulateGpsTick(18.6500, 72.8700, 50.0, 'Alibaug Detour'),
                          icon: const Icon(Icons.warning_amber_rounded, size: 16),
                          label: const Text('Simulate 15km Deviation Detour'),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.deepOrange, foregroundColor: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Geofence & Speed Alerts Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Safety & Geofence Alerts (${alerts.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        if (alerts.isNotEmpty)
                          TextButton(
                            onPressed: () => setState(() => _telemetryService.clearAlerts()),
                            child: const Text('Clear All'),
                          ),
                      ],
                    ),
                    if (alerts.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F8E9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFA5D6A7)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.shield_outlined, color: Color(0xFF2E7D32)),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Zero anomalies detected. Vehicle is on corridor within authorized speeds.',
                                style: TextStyle(color: Color(0xFF1B5E20), fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ...alerts.map((alert) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: alert.severity == 'critical' ? const Color(0xFFFFEBEE) : const Color(0xFFFFF8E1),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: alert.severity == 'critical' ? const Color(0xFFFFCDD2) : const Color(0xFFFFECB3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  alert.alertType == 'overspeeding' ? Icons.speed : Icons.alt_route,
                                  color: alert.severity == 'critical' ? Colors.red.shade700 : Colors.amber.shade900,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        alert.description,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                      Text(
                                        'Severity: ${alert.severity.toUpperCase()} • ${alert.detectedAt.toLocal().toString().substring(11, 19)}',
                                        style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    _telemetryService.acknowledgeAlert(alert.alertId);
                                    setState(() {});
                                  },
                                  child: Text(alert.isAcknowledged ? 'Acknowledged' : 'Dismiss'),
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

  Widget _metricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Text(title, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              ],
            ),
            const SizedBox(height: 6),
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color), overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary), overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
