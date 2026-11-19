import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../models/ride_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/ride_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/osm_coordinates.dart';
import '../../utils/platform_storage.dart';

class PostRideScreen extends StatefulWidget {
  const PostRideScreen({super.key});

  @override
  State<PostRideScreen> createState() => _PostRideScreenState();
}

class _PostRideScreenState extends State<PostRideScreen> {
  final _formKey = GlobalKey<FormState>();
  final _originCityController = TextEditingController();
  final _pickupPointController = TextEditingController();
  final _destCityController = TextEditingController();
  final _dropPointController = TextEditingController();
  final _priceController = TextEditingController(text: '250');
  final _carModelController =
      TextEditingController(text: 'Honda City (MH-01-AB-1234)');
  final _notesController = TextEditingController();

  final _originFocusNode = FocusNode();
  final _pickupFocusNode = FocusNode();
  final _destFocusNode = FocusNode();
  final _dropFocusNode = FocusNode();

  String? _activeField; // 'originCity', 'pickupPoint', 'destCity', 'dropPoint'
  Timer? _osmDebounceTimer;
  List<OsmLocation> _pickupOsmSuggestions = [];
  List<OsmLocation> _dropOsmSuggestions = [];
  OsmLocation? _selectedPickupOsm;
  OsmLocation? _selectedDropOsm;
  bool _isLoadingOsm = false;

  DateTime _departureDate = DateTime.now().add(const Duration(hours: 3));
  TimeOfDay _departureTime = const TimeOfDay(hour: 9, minute: 0);
  int _totalSeats = 3;
  bool _isPublishing = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      final demo = PlatformStorage.getItem('cs_demo_osm');
      if (demo == 'pickup') {
        _originCityController.text = 'Latur';
        _pickupPointController.text = 'Shivaji Chowk';
        _activeField = 'pickupPoint';
        _pickupOsmSuggestions = OsmGeoService.searchLocalLandmarks('Shivaji Chowk', cityContext: 'Latur');
      }
    }
  }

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

  @override
  void dispose() {
    _osmDebounceTimer?.cancel();
    _originCityController.dispose();
    _pickupPointController.dispose();
    _destCityController.dispose();
    _dropPointController.dispose();
    _priceController.dispose();
    _carModelController.dispose();
    _notesController.dispose();
    _originFocusNode.dispose();
    _pickupFocusNode.dispose();
    _destFocusNode.dispose();
    _dropFocusNode.dispose();
    super.dispose();
  }

  List<String> _getCitySuggestions(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];

    final prefixMatches = <String>[];
    final containsMatches = <String>[];

    for (final city in _kMasterCities) {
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

  void _onPickupQueryChanged(String query) {
    _osmDebounceTimer?.cancel();
    final local = OsmGeoService.searchLocalLandmarks(
      query,
      cityContext: _originCityController.text,
    );
    setState(() {
      _pickupOsmSuggestions = local;
      _isLoadingOsm = query.trim().length >= 3;
    });

    if (query.trim().length >= 3) {
      _osmDebounceTimer = Timer(const Duration(milliseconds: 350), () async {
        final results = await OsmGeoService.searchOsmLandmarks(
          query,
          cityContext: _originCityController.text,
        );
        if (mounted && _activeField == 'pickupPoint') {
          setState(() {
            _pickupOsmSuggestions = results;
            _isLoadingOsm = false;
          });
        }
      });
    }
  }

  void _onDropQueryChanged(String query) {
    _osmDebounceTimer?.cancel();
    final local = OsmGeoService.searchLocalLandmarks(
      query,
      cityContext: _destCityController.text,
    );
    setState(() {
      _dropOsmSuggestions = local;
      _isLoadingOsm = query.trim().length >= 3;
    });

    if (query.trim().length >= 3) {
      _osmDebounceTimer = Timer(const Duration(milliseconds: 350), () async {
        final results = await OsmGeoService.searchOsmLandmarks(
          query,
          cityContext: _destCityController.text,
        );
        if (mounted && _activeField == 'dropPoint') {
          setState(() {
            _dropOsmSuggestions = results;
            _isLoadingOsm = false;
          });
        }
      });
    }
  }

  void _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _departureDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked != null) {
      setState(() => _departureDate = picked);
    }
  }

  void _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _departureTime,
    );
    if (picked != null) {
      setState(() => _departureTime = picked);
    }
  }

  void _publishRide() async {
    if (!_formKey.currentState!.validate()) return;

    final origin = _originCityController.text.trim();
    final dest = _destCityController.text.trim();
    if (origin.toLowerCase() == dest.toLowerCase()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Origin and Destination cities cannot be the same.'),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    final price = double.tryParse(_priceController.text.trim());
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid positive price per seat.'),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }
    if (price > 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Price per seat exceeds maximum allowable limit (₹10,000).'),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    final fullDateTime = DateTime(
      _departureDate.year,
      _departureDate.month,
      _departureDate.day,
      _departureTime.hour,
      _departureTime.minute,
    );

    if (fullDateTime.isBefore(DateTime.now().subtract(const Duration(minutes: 5)))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Departure date and time cannot be in the past.'),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    final user = context.read<AuthProvider>().currentUser;
    setState(() => _isPublishing = true);

    final newRide = RideModel(
      rideId: const Uuid().v4(),
      driverId: user.uid,
      driverName: user.fullName,
      driverPhone: user.phone,
      carModel: _carModelController.text.trim(),
      originCity: origin,
      destinationCity: dest,
      pickupPoint: _pickupPointController.text.trim(),
      dropPoint: _dropPointController.text.trim(),
      pickupLat: _selectedPickupOsm?.lat,
      pickupLon: _selectedPickupOsm?.lon,
      dropLat: _selectedDropOsm?.lat,
      dropLon: _selectedDropOsm?.lon,
      departureTime: fullDateTime,
      totalSeats: _totalSeats,
      availableSeats: _totalSeats,
      pricePerSeat: price,
      notes: _notesController.text.trim(),
      status: 'scheduled',
      createdAt: DateTime.now(),
    );

    final success = await context.read<RideProvider>().postRide(newRide);
    setState(() => _isPublishing = false);

    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ride published successfully to Cloud Firestore!'),
          backgroundColor: AppTheme.success,
        ),
      );
      _formKey.currentState!.reset();
      _originCityController.clear();
      _pickupPointController.clear();
      _destCityController.clear();
      _dropPointController.clear();
      _notesController.clear();
      _selectedPickupOsm = null;
      _selectedDropOsm = null;
      setState(() => _activeField = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final originCitySuggestions = _activeField == 'originCity'
        ? _getCitySuggestions(_originCityController.text)
        : const <String>[];
    final destCitySuggestions = _activeField == 'destCity'
        ? _getCitySuggestions(_destCityController.text)
        : const <String>[];

    final isSameRoute = _originCityController.text.trim().isNotEmpty &&
        _destCityController.text.trim().isNotEmpty &&
        _originCityController.text.trim().toLowerCase() ==
            _destCityController.text.trim().toLowerCase();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hero Banner
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.25),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.add_road_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Publish an Empty Seat',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'OpenStreetMap Geocoded & Verified Waypoints',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // CARD 1: ROUTE & OPENSTREETMAP WAYPOINTS
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.route_rounded, color: AppTheme.primary, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'ROUTE INFORMATION & WAYPOINTS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textSecondary,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 1. ORIGIN CITY
                    TextFormField(
                      controller: _originCityController,
                      focusNode: _originFocusNode,
                      onTap: () => setState(() => _activeField = 'originCity'),
                      onChanged: (val) => setState(() => _activeField = 'originCity'),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Enter departure city' : null,
                      decoration: InputDecoration(
                        labelText: 'Leaving From (City / Area)',
                        hintText: 'e.g. Mumbai, Latur, Pune',
                        prefixIcon: const Icon(Icons.radio_button_checked, color: AppTheme.primary, size: 18),
                        suffixIcon: _originCityController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  setState(() {
                                    _originCityController.clear();
                                    _activeField = null;
                                  });
                                },
                              )
                            : null,
                      ),
                    ),
                    if (_activeField == 'originCity' && originCitySuggestions.isNotEmpty)
                      _buildCitySuggestionsDropdown(
                        suggestions: originCitySuggestions,
                        onSelect: (city) {
                          setState(() {
                            _originCityController.text = city;
                            _activeField = null;
                          });
                          _pickupFocusNode.requestFocus();
                        },
                      ),
                    const SizedBox(height: 12),

                    // 2. PICKUP LANDMARK (OPENSTREETMAP)
                    TextFormField(
                      controller: _pickupPointController,
                      focusNode: _pickupFocusNode,
                      onTap: () {
                        setState(() => _activeField = 'pickupPoint');
                        _onPickupQueryChanged(_pickupPointController.text);
                      },
                      onChanged: (val) {
                        setState(() => _activeField = 'pickupPoint');
                        _onPickupQueryChanged(val);
                      },
                      validator: (val) => val == null || val.trim().isEmpty ? 'Enter exact pickup landmark' : null,
                      decoration: InputDecoration(
                        labelText: 'Exact Pickup Landmark (OpenStreetMap)',
                        hintText: 'e.g. Shivaji Chowk of Latur, Dadar TT Circle',
                        prefixIcon: const Icon(Icons.trip_origin_rounded, color: Color(0xFF059669), size: 18),
                        suffixIcon: _pickupPointController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  setState(() {
                                    _pickupPointController.clear();
                                    _pickupOsmSuggestions = [];
                                    _activeField = null;
                                  });
                                },
                              )
                            : null,
                      ),
                    ),
                    if (_activeField == 'pickupPoint' && _pickupOsmSuggestions.isNotEmpty)
                      _buildOsmLandmarkSuggestionsDropdown(
                        suggestions: _pickupOsmSuggestions,
                        isPickup: true,
                        onSelect: (loc) {
                          setState(() {
                            _selectedPickupOsm = loc;
                            _pickupPointController.text = loc.title;
                            if (_originCityController.text.trim().isEmpty) {
                              _originCityController.text = loc.city;
                            }
                            _activeField = null;
                          });
                          _destFocusNode.requestFocus();
                        },
                      ),
                    const SizedBox(height: 16),

                    // 3. DESTINATION CITY
                    TextFormField(
                      controller: _destCityController,
                      focusNode: _destFocusNode,
                      onTap: () => setState(() => _activeField = 'destCity'),
                      onChanged: (val) => setState(() => _activeField = 'destCity'),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Enter destination city' : null,
                      decoration: InputDecoration(
                        labelText: 'Going To (City / Area)',
                        hintText: 'e.g. Pune, Latur, Nashik',
                        prefixIcon: const Icon(Icons.location_on_rounded, color: AppTheme.secondary, size: 18),
                        suffixIcon: _destCityController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  setState(() {
                                    _destCityController.clear();
                                    _activeField = null;
                                  });
                                },
                              )
                            : null,
                      ),
                    ),
                    if (_activeField == 'destCity' && destCitySuggestions.isNotEmpty)
                      _buildCitySuggestionsDropdown(
                        suggestions: destCitySuggestions,
                        onSelect: (city) {
                          setState(() {
                            _destCityController.text = city;
                            _activeField = null;
                          });
                          _dropFocusNode.requestFocus();
                        },
                      ),
                    const SizedBox(height: 12),

                    // 4. DROP LANDMARK (OPENSTREETMAP)
                    TextFormField(
                      controller: _dropPointController,
                      focusNode: _dropFocusNode,
                      onTap: () {
                        setState(() => _activeField = 'dropPoint');
                        _onDropQueryChanged(_dropPointController.text);
                      },
                      onChanged: (val) {
                        setState(() => _activeField = 'dropPoint');
                        _onDropQueryChanged(val);
                      },
                      validator: (val) => val == null || val.trim().isEmpty ? 'Enter exact drop landmark' : null,
                      decoration: InputDecoration(
                        labelText: 'Exact Drop Landmark (OpenStreetMap)',
                        hintText: 'e.g. Wakad Bridge, Gandhi Chowk, Shivaji Nagar',
                        prefixIcon: const Icon(Icons.location_on_rounded, color: Color(0xFFDC2626), size: 18),
                        suffixIcon: _dropPointController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  setState(() {
                                    _dropPointController.clear();
                                    _dropOsmSuggestions = [];
                                    _activeField = null;
                                  });
                                },
                              )
                            : null,
                      ),
                    ),
                    if (_activeField == 'dropPoint' && _dropOsmSuggestions.isNotEmpty)
                      _buildOsmLandmarkSuggestionsDropdown(
                        suggestions: _dropOsmSuggestions,
                        isPickup: false,
                        onSelect: (loc) {
                          setState(() {
                            _selectedDropOsm = loc;
                            _dropPointController.text = loc.title;
                            if (_destCityController.text.trim().isEmpty) {
                              _destCityController.text = loc.city;
                            }
                            _activeField = null;
                          });
                          _dropFocusNode.unfocus();
                        },
                      ),

                    // Same route inline alert
                    if (isSameRoute) ...[
                      const SizedBox(height: 12),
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
                                'Origin and destination cannot be the same city.',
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
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // CARD 2: SCHEDULE
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.event_note_rounded, color: AppTheme.primary, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'SCHEDULE & DEPARTURE',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textSecondary,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Departure Date', style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.calendar_today_rounded, size: 16, color: AppTheme.primary),
                                      const SizedBox(width: 6),
                                      Text(
                                        DateFormat('d MMM yyyy').format(_departureDate),
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: _pickTime,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Departure Time', style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.access_time_rounded, size: 16, color: AppTheme.secondary),
                                      const SizedBox(width: 6),
                                      Text(
                                        _departureTime.format(context),
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // CARD 3: VEHICLE & SEAT PRICING
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.directions_car_rounded, color: AppTheme.primary, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'VEHICLE & CAPACITY',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textSecondary,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _carModelController,
                      validator: (val) => val == null || val.trim().isEmpty ? 'Enter vehicle model' : null,
                      decoration: const InputDecoration(
                        labelText: 'Vehicle Model & Number',
                        hintText: 'e.g. Honda City (MH-01-AB-1234)',
                        prefixIcon: Icon(Icons.drive_eta_outlined, size: 18),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Available Seats', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  IconButton.filledTonal(
                                    onPressed: _totalSeats > 1 ? () => setState(() => _totalSeats--) : null,
                                    icon: const Icon(Icons.remove, size: 16),
                                    style: IconButton.styleFrom(
                                      padding: const EdgeInsets.all(8),
                                      minimumSize: const Size(36, 36),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    '$_totalSeats',
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                                  ),
                                  const SizedBox(width: 12),
                                  IconButton.filledTonal(
                                    onPressed: _totalSeats < 6 ? () => setState(() => _totalSeats++) : null,
                                    icon: const Icon(Icons.add, size: 16),
                                    style: IconButton.styleFrom(
                                      padding: const EdgeInsets.all(8),
                                      minimumSize: const Size(36, 36),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _priceController,
                            keyboardType: TextInputType.number,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return 'Enter price';
                              final p = double.tryParse(val.trim());
                              if (p == null || p <= 0) return 'Invalid price';
                              if (p > 10000) return 'Max ₹10,000';
                              return null;
                            },
                            decoration: const InputDecoration(
                              labelText: 'Price / Seat (₹)',
                              hintText: '250',
                              prefixIcon: Icon(Icons.currency_rupee_rounded, size: 18),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // CARD 4: NOTES
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.notes_rounded, color: AppTheme.primary, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'TRAVEL NOTES (OPTIONAL)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textSecondary,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Carpool Guidelines',
                        hintText: 'e.g. AC will be on, 1 small bag per person, no smoking.',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // PUBLISH BUTTON
              Container(
                height: 54,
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
                  onPressed: _isPublishing ? null : _publishRide,
                  icon: _isPublishing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_rounded, color: Colors.white, size: 22),
                  label: Text(
                    _isPublishing ? 'Publishing Ride...' : 'Publish Carpool Ride',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    ),
  ),
);
}

  Widget _buildCitySuggestionsDropdown({
    required List<String> suggestions,
    required ValueChanged<String> onSelect,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 10),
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
                        child: const Icon(Icons.location_city_rounded, size: 14, color: AppTheme.primaryDark),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          city,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppTheme.textPrimary),
                        ),
                      ),
                      const Icon(Icons.north_west_rounded, size: 13, color: AppTheme.textSecondary),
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

  Widget _buildOsmLandmarkSuggestionsDropdown({
    required List<OsmLocation> suggestions,
    required bool isPickup,
    required ValueChanged<OsmLocation> onSelect,
  }) {
    final color = isPickup ? const Color(0xFF059669) : const Color(0xFFDC2626);
    final bgBadge = isPickup ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2);
    final label = isPickup ? 'OPENSTREETMAP PICKUP LANDMARKS' : 'OPENSTREETMAP DROP LANDMARKS';

    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: const Color(0xFFF8FAFC),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.map_rounded, size: 14, color: color),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: color,
                          letterSpacing: 0.5,
                        ),
                      ),
                      if (_isLoadingOsm) ...[
                        const SizedBox(width: 8),
                        const SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ],
                    ],
                  ),
                  InkWell(
                    onTap: () => setState(() => _activeField = null),
                    child: const Icon(Icons.close, size: 15, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
            ...suggestions.map((loc) {
              return InkWell(
                onTap: () => onSelect(loc),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: bgBadge,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isPickup ? Icons.trip_origin_rounded : Icons.location_on_rounded,
                          size: 15,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              loc.landmark.isNotEmpty ? loc.landmark : loc.formattedAddress,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          loc.isOnlineOsm ? 'OSM LIVE' : 'OSM NODE',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ),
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
}
