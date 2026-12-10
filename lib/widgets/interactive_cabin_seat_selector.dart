import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Ultra-Advanced Interactive Vehicle Cabin Seat Selector
/// Provides a realistic airline/luxury-car style seat map where passengers can
/// inspect seat legroom, amenities, and interactively select their preferred seats.
class InteractiveCabinSeatSelector extends StatefulWidget {
  final int totalCapacity;
  final int availableSeats;
  final double pricePerSeat;
  final String carModel;
  final String driverName;
  final int selectedSeatsCount;
  final Function(int count, List<String> seatNames) onSeatsChanged;

  const InteractiveCabinSeatSelector({
    super.key,
    required this.totalCapacity,
    required this.availableSeats,
    required this.pricePerSeat,
    required this.carModel,
    required this.driverName,
    required this.selectedSeatsCount,
    required this.onSeatsChanged,
  });

  @override
  State<InteractiveCabinSeatSelector> createState() => _InteractiveCabinSeatSelectorState();
}

class _InteractiveCabinSeatSelectorState extends State<InteractiveCabinSeatSelector> {
  final Set<String> _selectedSeatIds = {'seat_front_passenger'};

  @override
  void initState() {
    super.initState();
    _syncInitialSeats();
  }

  void _syncInitialSeats() {
    _selectedSeatIds.clear();
    if (widget.selectedSeatsCount >= 1 && widget.availableSeats >= 1) {
      _selectedSeatIds.add('seat_front_passenger');
    }
    if (widget.selectedSeatsCount >= 2 && widget.availableSeats >= 2) {
      _selectedSeatIds.add('seat_back_window_left');
    }
    if (widget.selectedSeatsCount >= 3 && widget.availableSeats >= 3) {
      _selectedSeatIds.add('seat_back_window_right');
    }
  }

  void _toggleSeat(String seatId, bool isAvailable) {
    if (!isAvailable) return;

    setState(() {
      if (_selectedSeatIds.contains(seatId)) {
        if (_selectedSeatIds.length > 1) {
          _selectedSeatIds.remove(seatId);
        }
      } else {
        if (_selectedSeatIds.length < widget.availableSeats) {
          _selectedSeatIds.add(seatId);
        }
      }
    });

    widget.onSeatsChanged(
      _selectedSeatIds.length,
      _selectedSeatIds.toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double totalPrice = widget.pricePerSeat * _selectedSeatIds.length;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with vehicle & amenity indicators
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.airline_seat_recline_extra_rounded, color: AppTheme.primary, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Interactive Cabin Seat Layout',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        '${widget.carModel} • Maximum 2 Passengers in Back Row',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 13, color: Color(0xFF16A34A)),
                    const SizedBox(width: 4),
                    Text(
                      '${widget.availableSeats} Left',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF16A34A)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Cabin Schematic Visualizer Box
          Center(
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Front Windshield & Dashboard
                  Container(
                    height: 22,
                    decoration: BoxDecoration(
                      color: const Color(0xFF334155),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'WINDSHIELD / DASHBOARD',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ROW 1: Driver + Co-Passenger Seat
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      // Driver (Locked / Non-Selectable)
                      _seatNode(
                        id: 'seat_driver',
                        label: 'Driver',
                        subLabel: widget.driverName.split(' ')[0],
                        icon: Icons.sports_motorsports_rounded,
                        isDriver: true,
                        isSelected: false,
                        isAvailable: false,
                        onTap: () {},
                      ),

                      // Front Co-Passenger Seat
                      _seatNode(
                        id: 'seat_front_passenger',
                        label: 'Front Seat',
                        subLabel: 'Window',
                        icon: Icons.chair_rounded,
                        isDriver: false,
                        isSelected: _selectedSeatIds.contains('seat_front_passenger'),
                        isAvailable: widget.availableSeats >= 1,
                        onTap: () => _toggleSeat('seat_front_passenger', widget.availableSeats >= 1),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Middle Aisle Divider
                  Row(
                    children: [
                      Expanded(child: Container(height: 1, color: Colors.grey.shade300)),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'CENTER CONSOLE & AISLE',
                          style: TextStyle(fontSize: 8.5, letterSpacing: 1, color: Colors.grey, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Expanded(child: Container(height: 1, color: Colors.grey.shade300)),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ROW 2: Rear Cabin (Left Window, Spacious Buffer Middle, Right Window)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      // Rear Left Window Seat
                      _seatNode(
                        id: 'seat_back_window_left',
                        label: 'Rear Left',
                        subLabel: 'Window',
                        icon: Icons.chair_rounded,
                        isDriver: false,
                        isSelected: _selectedSeatIds.contains('seat_back_window_left'),
                        isAvailable: widget.availableSeats >= 2,
                        onTap: () => _toggleSeat('seat_back_window_left', widget.availableSeats >= 2),
                      ),

                      // Guaranteed Empty Middle Seat for Maximum Comfort
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.shield_outlined, size: 16, color: Color(0xFF0D9488)),
                            SizedBox(height: 3),
                            Text(
                              'EMPTY',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF0D9488)),
                            ),
                            Text(
                              'Buffer Space',
                              style: TextStyle(fontSize: 8, color: Colors.grey, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),

                      // Rear Right Window Seat
                      _seatNode(
                        id: 'seat_back_window_right',
                        label: 'Rear Right',
                        subLabel: 'Window',
                        icon: Icons.chair_rounded,
                        isDriver: false,
                        isSelected: _selectedSeatIds.contains('seat_back_window_right'),
                        isAvailable: widget.availableSeats >= 3,
                        onTap: () => _toggleSeat('seat_back_window_right', widget.availableSeats >= 3),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Trunk / Luggage Area
                  Container(
                    height: 20,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'BOOT / LUGGAGE COMPARTMENT',
                      style: TextStyle(
                        fontSize: 8.5,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Legend
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendDot(AppTheme.primary, 'Selected (${_selectedSeatIds.length})'),
              const SizedBox(width: 14),
              _legendDot(const Color(0xFFF1F5F9), 'Available', borderColor: const Color(0xFFCBD5E1)),
              const SizedBox(width: 14),
              _legendDot(const Color(0xFF0F172A), 'Driver'),
            ],
          ),
          const SizedBox(height: 16),

          // Price Calculation Capsule
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDFA),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF99F6E4)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_selectedSeatIds.length} Seat${_selectedSeatIds.length > 1 ? 's' : ''} Selected',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF0F766E)),
                    ),
                    Text(
                      '₹${widget.pricePerSeat.toStringAsFixed(0)} × ${_selectedSeatIds.length} seat(s)',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                    ),
                  ],
                ),
                Text(
                  '₹${totalPrice.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.primaryDark,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _seatNode({
    required String id,
    required String label,
    required String subLabel,
    required IconData icon,
    required bool isDriver,
    required bool isSelected,
    required bool isAvailable,
    required VoidCallback onTap,
  }) {
    Color bg;
    Color border;
    Color iconColor;
    Color textColor;

    if (isDriver) {
      bg = const Color(0xFF0F172A);
      border = const Color(0xFF1E293B);
      iconColor = Colors.white;
      textColor = Colors.white;
    } else if (isSelected) {
      bg = AppTheme.primary;
      border = AppTheme.primaryDark;
      iconColor = Colors.white;
      textColor = Colors.white;
    } else if (isAvailable) {
      bg = Colors.white;
      border = const Color(0xFFCBD5E1);
      iconColor = AppTheme.textSecondary;
      textColor = AppTheme.textPrimary;
    } else {
      bg = const Color(0xFFE2E8F0);
      border = const Color(0xFFCBD5E1);
      iconColor = Colors.grey;
      textColor = Colors.grey;
    }

    return InkWell(
      key: ValueKey('cabin_seat_$id'),
      onTap: isAvailable ? onTap : null,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 78,
        height: 78,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: isSelected ? 2.0 : 1.2),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 4,
                  ),
                ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: iconColor),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            Text(
              subLabel,
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white70 : (isDriver ? Colors.white60 : Colors.grey.shade600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label, {Color? borderColor}) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor ?? color),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}
