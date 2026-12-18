import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../providers/ride_provider.dart';
import '../../providers/booking_provider.dart';
import '../../models/ride_model.dart';
import '../../widgets/ride_card.dart';
import '../../widgets/recommended_rides_card.dart';
import '../../services/route_matching_service.dart';
import '../../theme/app_theme.dart';
import 'ride_detail_screen.dart';
import '../../widgets/telemetry_tracking_modal.dart';
import '../../widgets/driver_verification_modal.dart';
import '../../widgets/dynamic_pricing_modal.dart';
import '../../widgets/commuter_pass_modal.dart';
import '../../widgets/ride_preferences_modal.dart';
import '../../widgets/highway_corridor_radar_widget.dart';
import '../../widgets/route_restaurant_explorer_widget.dart';
import '../../services/highway_restaurant_service.dart';

class SearchRidesScreen extends StatefulWidget {
  const SearchRidesScreen({super.key});

  @override
  State<SearchRidesScreen> createState() => _SearchRidesScreenState();
}

class _SearchRidesScreenState extends State<SearchRidesScreen> {
  final _originController = TextEditingController();
  final _destController = TextEditingController();
  final _originFocusNode = FocusNode();
  final _destFocusNode = FocusNode();
  String? _activeField; // 'origin', 'dest', or null
  DateTime? _selectedDate;
  int _seatsRequested = 1;
  bool _hasSearched = false;
  String _sortOption = 'cheapest'; // 'cheapest', 'earliest', 'seats'
  String _datePreset = 'all'; // 'all', 'today', 'tomorrow', 'weekend'
  bool _filterPinkPool = false;
  bool _filterEvOnly = false;
  bool _filterTopRated = false;

  static const List<String> _kMasterCities = [
    'Mumbai',
    'Pune',
    'Dadar, Mumbai',
    'Thane, Mumbai',
    'Borivali, Mumbai',
    'Andheri, Mumbai',
    'Vashi, Navi Mumbai',
    'Panvel, Navi Mumbai',
    'Wakad, Pune',
    'Hinjewadi, Pune',
    'Shivajinagar, Pune',
    'Swargate, Pune',
    'Hadapsar, Pune',
    'Kothrud, Pune',
    'Nashik',
    'Latur',
    'Solapur',
    'Kolhapur',
    'Chhatrapati Sambhajinagar',
    'Nagpur',
    'Satara',
    'Ahmednagar',
    'Shirdi',
    'Goa',
    'Alibaug',
    'Lonavala',
    'Mahabaleshwar',
    'Ratnagiri',
    'Sangli',
    'Nanded',
    'Amravati',
    'Jalgaon',
    'Dhule',
  ];

  List<String> _getAllCities(List<RideModel> allRides) {
    final set = <String>{..._kMasterCities};
    for (final r in allRides) {
      if (r.originCity.trim().isNotEmpty) set.add(r.originCity.trim());
      if (r.destinationCity.trim().isNotEmpty) set.add(r.destinationCity.trim());
      if (r.pickupPoint.trim().isNotEmpty) set.add(r.pickupPoint.trim());
      if (r.dropPoint.trim().isNotEmpty) set.add(r.dropPoint.trim());
    }
    return set.toList();
  }

  List<String> _getSuggestions(String query, List<RideModel> allRides) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];

    final allCities = _getAllCities(allRides);
    final prefixMatches = <String>[];
    final containsMatches = <String>[];

    for (final city in allCities) {
      final lower = city.toLowerCase();
      if (lower.startsWith(q)) {
        prefixMatches.add(city);
      } else if (lower.contains(q)) {
        containsMatches.add(city);
      }
    }

    prefixMatches.sort((a, b) => a.length.compareTo(b.length));
    containsMatches.sort((a, b) => a.length.compareTo(b.length));

    return [...prefixMatches, ...containsMatches].take(5).toList();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<RideProvider>().loadRides();
      }
    });
  }

  @override
  void dispose() {
    _originController.dispose();
    _destController.dispose();
    _originFocusNode.dispose();
    _destFocusNode.dispose();
    super.dispose();
  }

  void _swapLocations() {
    setState(() {
      final temp = _originController.text;
      _originController.text = _destController.text;
      _destController.text = temp;
      _activeField = null;
    });
    if (_hasSearched) {
      _performSearch();
    }
  }

  Future<void> _performSearch() async {
    FocusScope.of(context).unfocus();
    setState(() => _activeField = null);
    final origin = _originController.text.trim();
    final dest = _destController.text.trim();

    if (origin.isNotEmpty &&
        dest.isNotEmpty &&
        origin.toLowerCase() == dest.toLowerCase()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: const [
              Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Expanded(child: Text('Pickup and destination locations cannot be the same city!')),
            ],
          ),
          backgroundColor: AppTheme.error,
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    setState(() {
      _hasSearched = true;
    });

    final rideProvider = context.read<RideProvider>();
    await rideProvider.searchRides(
          origin: origin,
          destination: dest,
          date: _selectedDate,
        );
    if (mounted && rideProvider.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(rideProvider.errorMessage!),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  Future<void> _selectQuickRoute(String origin, String destination) async {
    setState(() {
      _originController.text = origin;
      _destController.text = destination;
      _hasSearched = true;
      _activeField = null;
    });
    final rideProvider = context.read<RideProvider>();
    await rideProvider.searchRides(
          origin: origin,
          destination: destination,
          date: _selectedDate,
        );
    if (mounted && rideProvider.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(rideProvider.errorMessage!),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  void _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.primary,
              onPrimary: Colors.white,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
      if (_hasSearched) {
        _performSearch();
      }
    }
  }

  void _showSeatsPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        int tempSeats = _seatsRequested;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Number of Seats',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Select how many seats you need to reserve.',
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        onPressed: tempSeats > 1
                            ? () => setSheetState(() => tempSeats--)
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          '$tempSeats',
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: tempSeats < 4
                            ? () => setSheetState(() => tempSeats++)
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() => _seatsRequested = tempSeats);
                        Navigator.pop(ctx);
                        if (_hasSearched) _performSearch();
                      },
                      child: const Text('Confirm Seats'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _editSearch() {
    setState(() {
      _hasSearched = false;
      _activeField = null;
    });
  }

  void _resetToLanding() {
    setState(() {
      _originController.clear();
      _destController.clear();
      _selectedDate = null;
      _seatsRequested = 1;
      _hasSearched = false;
      _sortOption = 'cheapest';
      _activeField = null;
    });
    context.read<RideProvider>().loadRides();
  }

  List<RideModel> _sortRides(List<RideModel> list) {
    final sorted = List<RideModel>.from(list);
    if (_sortOption == 'cheapest') {
      sorted.sort((a, b) => a.pricePerSeat.compareTo(b.pricePerSeat));
    } else if (_sortOption == 'earliest') {
      sorted.sort((a, b) => a.departureTime.compareTo(b.departureTime));
    } else if (_sortOption == 'seats') {
      sorted.sort((a, b) => b.availableSeats.compareTo(a.availableSeats));
    }
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final rideProvider = context.watch<RideProvider>();
    final authProvider = context.watch<AuthProvider>();
    final currentUserId = authProvider.currentUser.uid;
    final userName = authProvider.currentUser.fullName.split(' ').first;

    // Filter by minimum seats requested & active quick filters
    var baseFiltered = rideProvider.searchResults
        .where((r) => r.availableSeats >= _seatsRequested)
        .toList();

    if (_filterPinkPool) {
      baseFiltered = baseFiltered.where((r) {
        final notes = r.notes.toLowerCase();
        final car = r.carModel.toLowerCase();
        return notes.contains('pink') || notes.contains('ladies') || notes.contains('women') || car.contains('pink');
      }).toList();
    }

    if (_filterEvOnly) {
      baseFiltered = baseFiltered.where((r) {
        final car = r.carModel.toLowerCase();
        final notes = r.notes.toLowerCase();
        return car.contains('ev') || car.contains('electric') || car.contains('nexon') || notes.contains('ev');
      }).toList();
    }

    if (_filterTopRated) {
      baseFiltered = baseFiltered.where((r) => r.availableSeats > 0).toList();
    }

    final sortedRides = _sortRides(baseFiltered);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: _hasSearched
              ? _buildSearchResultsView(sortedRides, rideProvider.isLoading, currentUserId)
              : _buildLandingPageView(userName, rideProvider.rides),
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. BLABLACAR-STYLE LANDING PAGE (Customer lands here with NO rides list)
  // ===========================================================================
  Widget _buildLandingPageView(String userName, List<RideModel> allRides) {
    final auth = context.watch<AuthProvider>();
    final bookingProvider = context.watch<BookingProvider>();
    final recommendations = RouteMatchingService.getRecommendations(
      availableRides: allRides,
      userBookings: bookingProvider.userBookings,
      userId: auth.currentUser.uid,
    );

    final originSuggestions = _activeField == 'origin'
        ? _getSuggestions(_originController.text, allRides)
        : const <String>[];
    final destSuggestions = _activeField == 'dest'
        ? _getSuggestions(_destController.text, allRides)
        : const <String>[];

    final isSameRoute = _originController.text.trim().isNotEmpty &&
        _destController.text.trim().isNotEmpty &&
        _originController.text.trim().toLowerCase() ==
            _destController.text.trim().toLowerCase();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Hero Banner
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: AppTheme.heroGradient,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryDark.withValues(alpha: 0.35),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.bolt_rounded, color: Color(0xFFFDE047), size: 14),
                          SizedBox(width: 4),
                          Text(
                            'LIVE INTERCITY CORRIDOR',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.eco_rounded, color: Color(0xFF6EE7B7), size: 13),
                          SizedBox(width: 4),
                          Text(
                            'Zero Surge',
                            style: TextStyle(
                              color: Color(0xFFD1FAE5),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Where do you want to go, $userName?',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Verified peer-to-peer carpool rides with fair fuel-split pricing and OpenStreetMap navigation.',
                  style: TextStyle(fontSize: 13.5, color: Color(0xFFE2E8F0), height: 1.4),
                ),
                const SizedBox(height: 14),

                // Live Mobility Corridor Radar Strip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF10B981),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          '14,820 Active Commuters • Mumbai ⇄ Pune: 2h 15m Normal Flow • 0 Monsoon Detours',
                          style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // BLABLACAR-STYLE SEARCH CARD
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: AppTheme.cardShadow,
            ),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Quick Corridor 1-Tap Pills
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Text(
                      'POPULAR HIGHWAY CORRIDORS',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    Text(
                      '1-Tap Autofill',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.primaryDark),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildQuickCorridorChip('🚗 Mumbai ⇄ Pune', 'Dadar, Mumbai', 'Wakad, Pune'),
                      const SizedBox(width: 6),
                      _buildQuickCorridorChip('🛣️ Pune ⇄ Nashik', 'Shivajinagar, Pune', 'Nashik'),
                      const SizedBox(width: 6),
                      _buildQuickCorridorChip('🏖️ Mumbai ⇄ Alibaug', 'Sewri, Mumbai', 'Alibaug'),
                      const SizedBox(width: 6),
                      _buildQuickCorridorChip('🌄 Pune ⇄ Mahabaleshwar', 'Swargate, Pune', 'Mahabaleshwar'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Origin Input
                TextField(
                  key: const ValueKey('search_origin_input'),
                  controller: _originController,
                  focusNode: _originFocusNode,
                  onTap: () => setState(() => _activeField = 'origin'),
                  onChanged: (val) => setState(() => _activeField = 'origin'),
                  decoration: InputDecoration(
                    hintText: 'Leaving from (e.g. Dadar, Mumbai)',
                    prefixIcon: const Icon(Icons.radio_button_checked, size: 20, color: AppTheme.primary),
                    suffixIcon: _originController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            tooltip: 'Clear',
                            onPressed: () {
                              setState(() {
                                _originController.clear();
                                _activeField = null;
                              });
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                if (_activeField == 'origin' && originSuggestions.isNotEmpty)
                  _buildSuggestionsDropdown(
                    suggestions: originSuggestions,
                    onSelect: (city) {
                      setState(() {
                        _originController.text = city;
                        _activeField = null;
                      });
                      _destFocusNode.requestFocus();
                    },
                  ),
                const SizedBox(height: 6),

                // Swap Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    InkWell(
                      onTap: _swapLocations,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.swap_vert_rounded, size: 16, color: AppTheme.primaryDark),
                            SizedBox(width: 4),
                            Text(
                              'Swap Route',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.primaryDark),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                const SizedBox(height: 6),

                // Destination Input
                TextField(
                  key: const ValueKey('search_dest_input'),
                  controller: _destController,
                  focusNode: _destFocusNode,
                  onTap: () => setState(() => _activeField = 'dest'),
                  onChanged: (val) => setState(() => _activeField = 'dest'),
                  decoration: InputDecoration(
                    hintText: 'Going to (e.g. Wakad, Pune)',
                    prefixIcon: const Icon(Icons.location_on_rounded, size: 20, color: AppTheme.secondary),
                    suffixIcon: _destController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            tooltip: 'Clear',
                            onPressed: () {
                              setState(() {
                                _destController.clear();
                                _activeField = null;
                              });
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                if (_activeField == 'dest' && destSuggestions.isNotEmpty)
                  _buildSuggestionsDropdown(
                    suggestions: destSuggestions,
                    onSelect: (city) {
                      setState(() {
                        _destController.text = city;
                        _activeField = null;
                      });
                      _destFocusNode.unfocus();
                    },
                  ),

                // Immediate Validation Notice: Same Route Prevention
                if (isSameRoute) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Row(
                      children: const [
                        Icon(Icons.error_outline_rounded, color: AppTheme.error, size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Pickup and destination locations cannot be the same city.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                // Date & Passengers Row Header with Quick Date Presets
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'DEPARTURE DATE & SEATS',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    Row(
                      children: [
                        _buildDatePresetChip('Any', 'all'),
                        const SizedBox(width: 4),
                        _buildDatePresetChip('Today', 'today'),
                        const SizedBox(width: 4),
                        _buildDatePresetChip('Tomorrow', 'tomorrow'),
                        const SizedBox(width: 4),
                        _buildDatePresetChip('Weekend', 'weekend'),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Date & Passengers Row
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded, size: 16, color: AppTheme.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _selectedDate == null
                                      ? 'Today / Any Date'
                                      : DateFormat('EEE, d MMM').format(_selectedDate!),
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: _showSeatsPicker,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.person_outline_rounded, size: 18, color: AppTheme.secondary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '$_seatsRequested ${_seatsRequested == 1 ? 'seat' : 'seats'}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Large Search Button
                Container(
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primary.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ElevatedButton.icon(
                    key: const ValueKey('search_carpools_btn'),
                    onPressed: _performSearch,
                    icon: const Icon(Icons.search_rounded, color: Colors.white, size: 20),
                    label: const Text(
                      'Search Carpools',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton.icon(
                    onPressed: _performSearch,
                    icon: const Icon(Icons.explore_rounded, size: 16, color: AppTheme.primaryDark),
                    label: const Text(
                      'Browse All Available Carpools',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppTheme.primaryDark),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Live Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        key: const ValueKey('filter_pink_pool_chip'),
                        avatar: const Icon(Icons.female_rounded, size: 14, color: Color(0xFFDB2777)),
                        label: const Text('Pink Pool (Ladies Only)'),
                        selected: _filterPinkPool,
                        selectedColor: const Color(0xFFFCE7F3),
                        checkmarkColor: const Color(0xFFDB2777),
                        backgroundColor: const Color(0xFFF8FAFC),
                        side: BorderSide(
                          color: _filterPinkPool ? const Color(0xFFF472B6) : const Color(0xFFE2E8F0),
                        ),
                        labelStyle: TextStyle(
                          color: _filterPinkPool ? const Color(0xFF9D174D) : AppTheme.textSecondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                        onSelected: (val) {
                          setState(() => _filterPinkPool = val);
                          if (_hasSearched) _performSearch();
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        key: const ValueKey('filter_ev_chip'),
                        avatar: const Icon(Icons.electric_car_rounded, size: 14, color: Color(0xFF0D9488)),
                        label: const Text('EV Eco-Ride'),
                        selected: _filterEvOnly,
                        selectedColor: const Color(0xFFCCFBF1),
                        checkmarkColor: const Color(0xFF0D9488),
                        backgroundColor: const Color(0xFFF8FAFC),
                        side: BorderSide(
                          color: _filterEvOnly ? const Color(0xFF2DD4BF) : const Color(0xFFE2E8F0),
                        ),
                        labelStyle: TextStyle(
                          color: _filterEvOnly ? const Color(0xFF115E59) : AppTheme.textSecondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                        onSelected: (val) {
                          setState(() => _filterEvOnly = val);
                          if (_hasSearched) _performSearch();
                        },
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        key: const ValueKey('filter_top_rated_chip'),
                        avatar: const Icon(Icons.star_rounded, size: 14, color: Color(0xFFD97706)),
                        label: const Text('★ 4.8+ Top Drivers'),
                        selected: _filterTopRated,
                        selectedColor: const Color(0xFFFEF3C7),
                        checkmarkColor: const Color(0xFFB45309),
                        backgroundColor: const Color(0xFFF8FAFC),
                        side: BorderSide(
                          color: _filterTopRated ? const Color(0xFFFCD34D) : const Color(0xFFE2E8F0),
                        ),
                        labelStyle: TextStyle(
                          color: _filterTopRated ? const Color(0xFF92400E) : AppTheme.textSecondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                        onSelected: (val) {
                          setState(() => _filterTopRated = val);
                          if (_hasSearched) _performSearch();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // LIVE HIGHWAY CORRIDOR RADAR & TELEMETRY
          HighwayCorridorRadarWidget(
            onSelectCorridor: (orig, dest) {
              setState(() {
                _originController.text = orig;
                _destController.text = dest;
                _activeField = null;
              });
              _performSearch();
            },
          ),

          // ENTERPRISE HIGHWAY INNOVATION & SMART COMMUTE HUB
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Row(
                      children: [
                        Icon(Icons.stars_rounded, color: Color(0xFF6366F1), size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Advanced Highway & Smart Commute Hub',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
                        ),
                      ],
                    ),
                    Chip(
                      label: Text('Enterprise v2.0', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                      backgroundColor: Color(0xFFEEF2FF),
                      labelStyle: TextStyle(color: Color(0xFF4F46E5)),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      // 1. Live Telemetry & Geofence
                      _buildFeatureHubCard(
                        key: const ValueKey('hub_telemetry_btn'),
                        icon: Icons.satellite_alt_rounded,
                        color: AppTheme.primary,
                        title: 'Live Telemetry',
                        subtitle: 'Corridor & Geofence',
                        onTap: () => showDialog(
                          context: context,
                          builder: (_) => const TelemetryTrackingModal(),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // 2. Driver KYC & Trust Score
                      _buildFeatureHubCard(
                        key: const ValueKey('hub_kyc_btn'),
                        icon: Icons.verified_user_rounded,
                        color: const Color(0xFFFFA000),
                        title: 'Driver KYC',
                        subtitle: 'Trust Score 0-100',
                        onTap: () => showDialog(
                          context: context,
                          builder: (_) => DriverVerificationModal(
                            driverId: auth.currentUser.uid,
                            driverName: auth.currentUser.fullName,
                            isDriverOwner: auth.currentUser.userRole == 'driver',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // 3. Dynamic Pricing & FASTag Toll Split
                      _buildFeatureHubCard(
                        key: const ValueKey('hub_pricing_btn'),
                        icon: Icons.currency_rupee_rounded,
                        color: AppTheme.accent,
                        title: 'Dynamic Fare',
                        subtitle: 'Surge & FASTag Toll',
                        onTap: () => showDialog(
                          context: context,
                          builder: (_) => const DynamicPricingModal(),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // 4. Commuter Pass & Recurring Pools
                      _buildFeatureHubCard(
                        key: const ValueKey('hub_commuter_btn'),
                        icon: Icons.confirmation_num_rounded,
                        color: const Color(0xFF00897B),
                        title: 'Commuter Pass',
                        subtitle: 'Daily Carpool Pools',
                        onTap: () => showDialog(
                          context: context,
                          builder: (_) => CommuterPassModal(
                            userId: auth.currentUser.uid,
                            userName: auth.currentUser.fullName,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // 5. Smart Ride Preferences & Women-Only Pink Pool
                      _buildFeatureHubCard(
                        key: const ValueKey('hub_preferences_btn'),
                        icon: Icons.tune_rounded,
                        color: const Color(0xFFEC4899),
                        title: 'Ride Preferences',
                        subtitle: 'Pink Pool & Comfort',
                        onTap: () => showDialog(
                          context: context,
                          builder: (_) => const RidePreferencesModal(),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // 6. Highway Route Food Hubs & Dhabas (600+ Real Maharashtra Eateries)
                      _buildFeatureHubCard(
                        key: const ValueKey('hub_restaurants_btn'),
                        icon: Icons.restaurant_menu_rounded,
                        color: const Color(0xFF059669),
                        title: 'Route Food Stops',
                        subtitle: '${HighwayRestaurantService.totalCount} Real Eateries',
                        onTap: () => showHighwayRestaurantModal(
                          context,
                          originCity: _originController.text,
                          destinationCity: _destController.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // AI ROUTE MATCH RECOMMENDATIONS
          if (recommendations.isNotEmpty) ...[
            RecommendedRidesSection(recommendations: recommendations),
            const SizedBox(height: 20),
          ],

          // POPULAR HIGHWAY CORRIDORS (Quick 1-Tap Search)
          Row(
            children: const [
              Icon(Icons.trending_up_rounded, color: AppTheme.primary, size: 20),
              SizedBox(width: 8),
              Text(
                'Popular Highway Corridors',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width > 600 ? 2 : 1,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: MediaQuery.of(context).size.width > 600 ? 2.6 : 3.4,
            children: [
              _buildQuickRouteCard(
                origin: 'Mumbai',
                destination: 'Pune',
                price: '₹250',
                details: 'Express Highway • Dadar ➔ Wakad',
                icon: Icons.flash_on_rounded,
                iconColor: Colors.amber.shade700,
              ),
              _buildQuickRouteCard(
                origin: 'Pune',
                destination: 'Latur',
                price: '₹450',
                details: 'Highway Corridor • Via Solapur',
                icon: Icons.route_rounded,
                iconColor: AppTheme.secondary,
              ),
              _buildQuickRouteCard(
                origin: 'Dadar',
                destination: 'Nashik',
                price: '₹300',
                details: 'Daily Commute • Pritam Hotel ➔ Dwarka',
                icon: Icons.directions_car_rounded,
                iconColor: AppTheme.primary,
              ),
              _buildQuickRouteCard(
                origin: 'Thane',
                destination: 'Pune',
                price: '₹280',
                details: 'Expressway • Majiwada ➔ Shivaji Nagar',
                icon: Icons.speed_rounded,
                iconColor: Colors.purple.shade600,
              ),
            ],
          ),
          const SizedBox(height: 26),

          // WHY COMMUTESHARE (TRUST & VALUE PROPS)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: AppTheme.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Why Carpool with CommuteShare?',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 14),
                _buildBenefitRow(
                  icon: Icons.savings_rounded,
                  iconColor: AppTheme.success,
                  title: 'Zero Commission Fuel Splitting',
                  description: 'Split real petrol and toll costs with zero commercial surge markups.',
                ),
                const Divider(height: 20, color: Color(0xFFF1F5F9)),
                _buildBenefitRow(
                  icon: Icons.verified_user_rounded,
                  iconColor: AppTheme.secondary,
                  title: 'ID-Verified Drivers & Reviews',
                  description: 'Real-time running average community star ratings and verified car plates.',
                ),
                const Divider(height: 20, color: Color(0xFFF1F5F9)),
                _buildBenefitRow(
                  icon: Icons.eco_rounded,
                  iconColor: Colors.teal,
                  title: 'Sustainable Regional Transit',
                  description: 'Offset up to 6 kg of vehicular CO2 per intercity commute.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickRouteCard({
    required String origin,
    required String destination,
    required String price,
    required String details,
    required IconData icon,
    required Color iconColor,
  }) {
    return InkWell(
      onTap: () => _selectQuickRoute(origin, destination),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [iconColor.withValues(alpha: 0.15), iconColor.withValues(alpha: 0.05)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: iconColor.withValues(alpha: 0.2)),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Text(
                        origin,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: AppTheme.textPrimary),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(Icons.arrow_forward_rounded, size: 14, color: AppTheme.primary),
                      ),
                      Text(
                        destination,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: AppTheme.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    details,
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: Colors.grey.shade600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                gradient: AppTheme.electricTealGradient,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                price,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefitRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600, height: 1.3),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSuggestionsDropdown({
    required List<String> suggestions,
    required ValueChanged<String> onSelect,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              color: const Color(0xFFF8FAFC),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.bolt_rounded, size: 14, color: AppTheme.primary),
                      SizedBox(width: 4),
                      Text(
                        'INSTANT CITY SUGGESTIONS',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDark,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () => setState(() => _activeField = null),
                    child: const Icon(Icons.close, size: 15, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
            ...suggestions.map((city) {
              return InkWell(
                onTap: () => onSelect(city),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.location_city_rounded, size: 15, color: AppTheme.primary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          city,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const Icon(Icons.north_west_rounded, size: 14, color: AppTheme.textSecondary),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. SEARCH RESULTS VIEW (Shown ONLY when the customer performs a search)
  // ===========================================================================
  Widget _buildSearchResultsView(List<RideModel> sortedRides, bool isLoading, String currentUserId) {
    final originText = _originController.text.trim();
    final destText = _destController.text.trim();
    final routeTitle = (originText.isNotEmpty && destText.isNotEmpty)
        ? '$originText ➔ $destText'
        : originText.isNotEmpty
            ? 'Departing $originText'
            : destText.isNotEmpty
                ? 'Arriving at $destText'
                : 'All Available Carpools';

    return Column(
      children: [
        // Sticky Search Bar / Modifier Banner
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: AppTheme.cardShadow,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: _resetToLanding,
                    icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.primaryDark),
                    tooltip: 'Back to Search Home',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          routeTitle,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_selectedDate == null ? 'Any Date' : DateFormat('d MMM yyyy').format(_selectedDate!)} • $_seatsRequested ${_seatsRequested == 1 ? 'seat' : 'seats'} requested',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _editSearch,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Change', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const Divider(height: 18, color: Color(0xFFF1F5F9)),

              // Sort Filters Row
              Row(
                children: [
                  const Text('Sort by:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
                  const SizedBox(width: 8),
                  _buildSortChip(label: 'Cheapest', value: 'cheapest'),
                  const SizedBox(width: 6),
                  _buildSortChip(label: 'Earliest', value: 'earliest'),
                  const SizedBox(width: 6),
                  _buildSortChip(label: 'Seats', value: 'seats'),
                ],
              ),
            ],
          ),
        ),

        // Results Count Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Available Carpools (${sortedRides.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              if (sortedRides.isNotEmpty)
                Row(
                  children: const [
                    Icon(Icons.check_circle_rounded, size: 14, color: AppTheme.success),
                    SizedBox(width: 4),
                    Text(
                      'Live Cloud Sync',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.success,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),

        // Rides List
        Expanded(
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : sortedRides.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.search_off_rounded,
                                size: 40,
                                color: AppTheme.primary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No Matching Carpools Found',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No drivers have scheduled a trip matching "$routeTitle" on this date.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.4),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: _resetToLanding,
                              icon: const Icon(Icons.arrow_back_rounded, size: 16),
                              label: const Text('Back to Search Home'),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: sortedRides.length,
                      itemBuilder: (context, index) {
                        final ride = sortedRides[index];
                        final isOwnRide = ride.driverId == currentUserId;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (isOwnRide)
                              Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.amber.shade300),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFFB45309)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Your Carpool (Driver View) • Self-booking guarded',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.amber.shade900),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            RideCard(
                              ride: ride,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => RideDetailScreen(ride: ride),
                                  ),
                                );
                              },
                            ),
                          ],
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildSortChip({required String label, required String value}) {
    final isSelected = _sortOption == value;
    return InkWell(
      onTap: () => setState(() => _sortOption = value),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildQuickCorridorChip(String label, String origin, String dest) {
    return InkWell(
      onTap: () {
        setState(() {
          _originController.text = origin;
          _destController.text = dest;
          _activeField = null;
        });
        _performSearch();
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
        ),
      ),
    );
  }

  Widget _buildDatePresetChip(String label, String preset) {
    final isSelected = _datePreset == preset;
    return InkWell(
      onTap: () {
        setState(() {
          _datePreset = preset;
          final now = DateTime.now();
          if (preset == 'today') {
            _selectedDate = DateTime(now.year, now.month, now.day);
          } else if (preset == 'tomorrow') {
            final tomorrow = now.add(const Duration(days: 1));
            _selectedDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
          } else if (preset == 'weekend') {
            final daysUntilSat = (DateTime.saturday - now.weekday + 7) % 7;
            final sat = now.add(Duration(days: daysUntilSat == 0 ? 7 : daysUntilSat));
            _selectedDate = DateTime(sat.year, sat.month, sat.day);
          } else {
            _selectedDate = null;
          }
        });
        if (_hasSearched) _performSearch();
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureHubCard({
    required Key key,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 140,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: Colors.white, size: 16),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade900),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
