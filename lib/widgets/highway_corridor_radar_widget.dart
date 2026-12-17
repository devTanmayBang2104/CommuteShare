import 'package:flutter/material.dart';
import '../services/highway_restaurant_service.dart';
import '../theme/app_theme.dart';
import 'route_restaurant_explorer_widget.dart';

/// Ultra-Advanced Live Highway Corridor Radar & Conditions Widget
/// Displays real-time highway status, toll plaza wait times, weather, and elevation profiles.
class HighwayCorridorRadarWidget extends StatefulWidget {
  final Function(String origin, String dest)? onSelectCorridor;

  const HighwayCorridorRadarWidget({
    super.key,
    this.onSelectCorridor,
  });

  @override
  State<HighwayCorridorRadarWidget> createState() => _HighwayCorridorRadarWidgetState();
}

class _HighwayCorridorRadarWidgetState extends State<HighwayCorridorRadarWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  int _selectedCorridorIndex = 0;

  final List<Map<String, dynamic>> _corridors = [
    {
      'title': 'Mumbai ⇄ Pune Expressway',
      'highway': 'NH 48 / Yashwantrao Chavan Expwy',
      'origin': 'Dadar, Mumbai',
      'dest': 'Wakad, Pune',
      'distance': '148 km',
      'travelTime': '2h 15m',
      'trafficStatus': 'Smooth Flow',
      'trafficColor': Color(0xFF10B981),
      'activeCarpools': 28,
      'weather': '24°C • Clear Skies',
      'weatherIcon': Icons.wb_sunny_rounded,
      'tollInfo': 'FASTag: 0 min wait • ₹320 toll',
      'waypoints': [
        {'name': 'Dadar / Vashi', 'type': 'origin', 'elev': '12m', 'status': 'Clear'},
        {'name': 'Khalapur Toll', 'type': 'toll', 'elev': '48m', 'status': 'Normal (FASTag)'},
        {'name': 'Bhor Ghat / Khandala', 'type': 'ghat', 'elev': '560m', 'status': 'Gentle Fog'},
        {'name': 'Urse Toll Plaza', 'type': 'toll', 'elev': '590m', 'status': 'No Queue'},
        {'name': 'Wakad / Hinjewadi', 'type': 'dest', 'elev': '570m', 'status': 'Clear'},
      ],
    },
    {
      'title': 'Pune ⇄ Nashik Corridor',
      'highway': 'NH 60 Intercity Expressway',
      'origin': 'Shivajinagar, Pune',
      'dest': 'Nashik',
      'distance': '212 km',
      'travelTime': '4h 10m',
      'trafficStatus': 'Moderate',
      'trafficColor': Color(0xFFF59E0B),
      'activeCarpools': 14,
      'weather': '27°C • Sunny',
      'weatherIcon': Icons.wb_sunny_outlined,
      'tollInfo': 'FASTag: 2 min wait • ₹195 toll',
      'waypoints': [
        {'name': 'Shivajinagar', 'type': 'origin', 'elev': '560m', 'status': 'City Traffic'},
        {'name': 'Bhosari / Chakan', 'type': 'toll', 'elev': '580m', 'status': 'Normal'},
        {'name': 'Alephata', 'type': 'waypoint', 'elev': '620m', 'status': 'Clear'},
        {'name': 'Sinnar Toll', 'type': 'toll', 'elev': '650m', 'status': 'Normal'},
        {'name': 'Nashik Central', 'type': 'dest', 'elev': '600m', 'status': 'Clear'},
      ],
    },
    {
      'title': 'Mumbai ⇄ Alibaug Coastal Route',
      'highway': 'Atal Setu (MTHL) + Coastal Link',
      'origin': 'Sewri, Mumbai',
      'dest': 'Alibaug',
      'distance': '96 km',
      'travelTime': '1h 45m',
      'trafficStatus': 'High Speed',
      'trafficColor': Color(0xFF0D9488),
      'activeCarpools': 19,
      'weather': '29°C • Coastal Breeze',
      'weatherIcon': Icons.air_rounded,
      'tollInfo': 'MTHL FASTag: ₹250',
      'waypoints': [
        {'name': 'Sewri MTHL Entry', 'type': 'origin', 'elev': '5m', 'status': 'Clear (100 km/h)'},
        {'name': 'Chirle / Nhava Sheva', 'type': 'toll', 'elev': '15m', 'status': 'Normal'},
        {'name': 'Pen Bypass', 'type': 'waypoint', 'elev': '25m', 'status': 'Smooth'},
        {'name': 'Vadkhal Naka', 'type': 'waypoint', 'elev': '20m', 'status': 'Moderate'},
        {'name': 'Alibaug Beach Road', 'type': 'dest', 'elev': '8m', 'status': 'Clear'},
      ],
    },
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.25).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _corridors[_selectedCorridorIndex];

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, child) {
                        return Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: active['trafficColor'],
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: (active['trafficColor'] as Color).withValues(alpha: 0.5),
                                blurRadius: 6 * _pulseAnimation.value,
                                spreadRadius: 2 * _pulseAnimation.value,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Live Highway Telemetry Radar',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (active['trafficColor'] as Color).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: (active['trafficColor'] as Color).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.radar_rounded, size: 13, color: active['trafficColor']),
                      const SizedBox(width: 4),
                      Text(
                        '${active['trafficStatus']}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: active['trafficColor'],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Corridor Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: List.generate(_corridors.length, (idx) {
                final isSelected = idx == _selectedCorridorIndex;
                final c = _corridors[idx];
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      c['title'],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        color: isSelected ? Colors.white : AppTheme.textSecondary,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: AppTheme.primary,
                    backgroundColor: const Color(0xFFF1F5F9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    showCheckmark: false,
                    onSelected: (val) {
                      if (val) {
                        setState(() => _selectedCorridorIndex = idx);
                      }
                    },
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),

          // Corridor Live Snapshot Banner
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF0F172A),
                    const Color(0xFF1E293B),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            active['title'],
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            active['highway'],
                            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            key: const ValueKey('corridor_radar_food_btn'),
                            onPressed: () {
                              showHighwayRestaurantModal(
                                context,
                                initialCorridor: active['title'],
                              );
                            },
                            icon: const Icon(Icons.restaurant_menu_rounded, size: 13, color: Color(0xFF6EE7B7)),
                            label: Text('${HighwayRestaurantService.totalCount} Eateries', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6EE7B7))),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFF059669)),
                              backgroundColor: const Color(0xFF064E3B).withValues(alpha: 0.5),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            key: const ValueKey('corridor_radar_autofill_btn'),
                            onPressed: () {
                              if (widget.onSelectCorridor != null) {
                                widget.onSelectCorridor!(active['origin'], active['dest']);
                              }
                            },
                            icon: const Icon(Icons.flash_on_rounded, size: 14),
                            label: const Text('Auto-Search', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white12, height: 1),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _metricBadge(Icons.timer_outlined, active['travelTime'], 'Avg Travel Time'),
                      _metricBadge(Icons.straighten_rounded, active['distance'], 'Distance'),
                      _metricBadge(Icons.toll_outlined, 'FASTag Ready', 'Express Tolls'),
                      _metricBadge(active['weatherIcon'] as IconData, active['weather'].toString().split('•')[0].trim(), 'Live Weather'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Visual Elevation & Milestone Timeline
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'HIGHWAY ELEVATION & WAYPOINT CONDITIONS',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 64,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: (active['waypoints'] as List).length,
                    separatorBuilder: (context, index) => Container(
                      width: 24,
                      alignment: Alignment.center,
                      child: Container(height: 2, color: const Color(0xFFCBD5E1)),
                    ),
                    itemBuilder: (context, i) {
                      final wp = (active['waypoints'] as List)[i];
                      final isOrigin = wp['type'] == 'origin';
                      final isDest = wp['type'] == 'dest';
                      final isToll = wp['type'] == 'toll';
                      final isGhat = wp['type'] == 'ghat';

                      Color dotColor = AppTheme.primary;
                      IconData dotIcon = Icons.circle;
                      if (isOrigin) {
                        dotColor = AppTheme.primaryDark;
                        dotIcon = Icons.trip_origin_rounded;
                      } else if (isDest) {
                        dotColor = AppTheme.secondary;
                        dotIcon = Icons.location_on_rounded;
                      } else if (isToll) {
                        dotColor = const Color(0xFFF59E0B);
                        dotIcon = Icons.toll_rounded;
                      } else if (isGhat) {
                        dotColor = const Color(0xFF8B5CF6);
                        dotIcon = Icons.landscape_rounded;
                      }

                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(dotIcon, size: 14, color: dotColor),
                              const SizedBox(width: 4),
                              Text(
                                wp['name'],
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${wp['elev']} • ${wp['status']}',
                            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _metricBadge(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFF5EEAD4), size: 16),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 9.5),
        ),
      ],
    );
  }
}
