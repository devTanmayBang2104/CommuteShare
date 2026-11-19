import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/ride_provider.dart';
import '../../models/booking_model.dart';
import '../../models/ride_model.dart';
import '../../theme/app_theme.dart';
import '../../widgets/osm_map_widget.dart';
import '../../utils/platform_storage.dart';
import '../../services/mock_data.dart';

class MyTripsScreen extends StatefulWidget {
  const MyTripsScreen({super.key});

  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends State<MyTripsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final auth = context.read<AuthProvider>();
        final user = auth.currentUser;
        context.read<BookingProvider>().loadUserBookings(user.uid);
        if (user.userRole == 'driver') {
          context.read<BookingProvider>().loadDriverBookings(user.uid);
        }
        context.read<RideProvider>().loadRides();

        if (kIsWeb) {
          final modal = PlatformStorage.getItem('cs_modal');
          final sampleBooking = BookingModel(
            bookingId: 'b_demo_pass_1',
            rideId: 'ride_mock_001',
            passengerId: '4lkCxfH7aGYVKKbzlwVu08jwJIk2',
            passengerName: 'Rahul Sharma',
            passengerPhone: '+91 9123456780',
            driverId: 'ySR3l4KYs2NgUKC4NmmPymINnce2',
            driverName: 'Tanmay Bange',
            originCity: 'Mumbai',
            destinationCity: 'Pune',
            seatsBooked: 2,
            totalPrice: 500.0,
            status: modal == 'rating' ? 'completed' : 'confirmed',
            otp: '8421',
            departureTime: DateTime.now().add(const Duration(hours: 4)),
            bookedAt: DateTime.now().subtract(const Duration(hours: 2)),
          );

          if (modal == 'verify_otp') {
            _showVerifyOtpDialog(context, sampleBooking, () {});
          } else if (modal == 'route_map') {
            _showOsmMapModal(context, sampleBooking);
          } else if (modal == 'complete_trip') {
            _showCompleteRideDialog(context, MockData.initialRides.first);
          } else if (modal == 'rating') {
            _showRatingDialog(context, sampleBooking);
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showRatingDialog(BuildContext context, BookingModel booking) {
    if (booking.status != 'completed') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Trip must be completed before submitting a driver rating!'),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    double selectedRating = 5.0;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: const [
              Icon(Icons.star_rounded, color: Colors.amber, size: 30),
              SizedBox(width: 8),
              Text('Rate Your Trip', style: TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${booking.originCity} ➔ ${booking.destinationCity}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(height: 4),
              Text(
                'Driver: ${booking.driverName}',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starValue = index + 1.0;
                  return IconButton(
                    iconSize: 42,
                    onPressed: () {
                      setDialogState(() => selectedRating = starValue);
                    },
                    icon: Icon(
                      starValue <= selectedRating ? Icons.star_rounded : Icons.star_border_rounded,
                      color: Colors.amber,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Text(
                  _ratingLabel(selectedRating),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Color(0xFFB45309)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Submit Rating'),
              onPressed: () async {
                Navigator.pop(ctx);
                final bookingProvider = context.read<BookingProvider>();
                final rideProvider = context.read<RideProvider>();
                final messenger = ScaffoldMessenger.of(context);
                final authUser = context.read<AuthProvider>().currentUser;

                String driverId = booking.driverId;
                if (driverId.isEmpty) {
                  final matchingRide = rideProvider.rides
                      .where((r) => r.rideId == booking.rideId)
                      .firstOrNull;
                  if (matchingRide != null) driverId = matchingRide.driverId;
                }

                final success = await bookingProvider.rateBooking(
                  booking.bookingId,
                  selectedRating,
                  driverId,
                );
                if (!mounted) return;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      success
                          ? 'Thank you! You rated this trip ${selectedRating.toInt()} ⭐'
                          : 'Failed to submit rating. Please try again.',
                    ),
                    backgroundColor: success ? AppTheme.success : AppTheme.error,
                  ),
                );
                bookingProvider.loadUserBookings(authUser.uid);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showCompleteRideDialog(BuildContext context, RideModel ride) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: const [
            Icon(Icons.flag_circle_rounded, color: AppTheme.success, size: 28),
            SizedBox(width: 8),
            Text('Complete Trip', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        content: Text(
          'Mark carpool from ${ride.originCity} to ${ride.destinationCity} as completed?\n\nThis will finalize all passenger bookings and unlock passenger reviews and ratings.',
          style: const TextStyle(height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.success),
            onPressed: () async {
              Navigator.pop(ctx);
              final rideProv = context.read<RideProvider>();
              final bookProv = context.read<BookingProvider>();
              await rideProv.updateRideStatus(ride.rideId, 'completed');
              await bookProv.completeRideAndBookings(ride.rideId);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Trip marked as completed! Passenger ratings are now unlocked.'),
                    backgroundColor: AppTheme.success,
                  ),
                );
              }
            },
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Complete Trip'),
          ),
        ],
      ),
    );
  }

  void _showVerifyOtpDialog(BuildContext context, BookingModel booking, VoidCallback onVerified) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: const [
            Icon(Icons.key_rounded, color: Color(0xFFB45309), size: 28),
            SizedBox(width: 8),
            Text('Verify Passenger OTP', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Passenger: ${booking.passengerName} (${booking.seatsBooked} seat(s))',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(
              'Ask passenger for their 4-digit Ride Start OTP to verify boarding.',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              maxLength: 4,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 8),
              decoration: InputDecoration(
                hintText: '••••',
                counterText: '',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              final entered = controller.text.trim();
              if (entered.length != 4) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter the 4-digit OTP provided by the passenger.'),
                    backgroundColor: AppTheme.error,
                  ),
                );
                return;
              }

              final success = await context.read<BookingProvider>().verifyOtp(booking.bookingId, entered);
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      success
                          ? '✅ Passenger OTP verified! Ride is now in progress.'
                          : '❌ Invalid OTP. Please ask the passenger for their ride OTP and try again.',
                    ),
                    backgroundColor: success ? AppTheme.success : AppTheme.error,
                  ),
                );
              }
              if (success) {
                onVerified();
              }
            },
            icon: const Icon(Icons.verified_user_rounded, size: 18),
            label: const Text('Verify & Board'),
          ),
        ],
      ),
    );
  }

  void _showOsmMapModal(BuildContext context, BookingModel booking) {
    final rideProvider = Provider.of<RideProvider>(context, listen: false);
    final ride = rideProvider.rides.cast<RideModel?>().firstWhere(
      (r) => r?.rideId == booking.rideId,
      orElse: () => null,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        builder: (_, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Trip Route & Live Map',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OsmMapWidget(
                originCity: booking.originCity,
                destinationCity: booking.destinationCity,
                pickupPoint: ride?.pickupPoint,
                dropPoint: ride?.dropPoint,
                pickupLat: ride?.pickupLat,
                pickupLon: ride?.pickupLon,
                dropLat: ride?.dropLat,
                dropLon: ride?.dropLon,
                height: 320,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _ratingLabel(double rating) {
    if (rating >= 5) return '⭐ 5.0 - Excellent Trip!';
    if (rating >= 4) return '👍 4.0 - Great Experience!';
    if (rating >= 3) return '😊 3.0 - Good Ride';
    if (rating >= 2) return '😐 2.0 - Average Ride';
    return '😞 1.0 - Poor Experience';
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;
    final bookingProvider = context.watch<BookingProvider>();
    final rideProvider = context.watch<RideProvider>();

    final userBookings = bookingProvider.userBookings;
    final offeredRides = rideProvider.rides.where((r) {
      if (r.driverId == user.uid) return true;
      if (user.userRole == 'driver') {
        if (r.driverId == 'ySR3l4KYs2NgUKC4NmmPymINnce2') return true;
        if (user.fullName.isNotEmpty &&
            r.driverName.toLowerCase().contains(user.fullName.toLowerCase())) {
          return true;
        }
      }
      return false;
    }).toList();

    final isCustomer = user.userRole == 'passenger';

    // 1. PASSENGER VIEW: Dedicated "My Bookings" screen with NO "Offered" tab!
    if (isCustomer) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              gradient: AppTheme.secondaryGradient,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.confirmation_num_rounded, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'My Bookings',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                              letterSpacing: -0.3,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh_rounded),
                        tooltip: 'Refresh Bookings',
                        onPressed: () {
                          context.read<BookingProvider>().loadUserBookings(user.uid);
                          context.read<RideProvider>().loadRides();
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(child: _buildBookedList(userBookings, bookingProvider)),
              ],
            ),
          ),
        ),
      );
    }

    // 2. DRIVER VIEW: Shows "Driver Trips & History" with Tabs (Offered as primary tab)
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            gradient: AppTheme.primaryGradient,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.history_edu_rounded, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Driver Trips & History',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                            letterSpacing: -0.3,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded),
                      tooltip: 'Refresh Trips',
                      onPressed: () {
                        context.read<BookingProvider>().loadDriverBookings(user.uid);
                        context.read<RideProvider>().loadRides();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Segmented Pill Tab Bar for Driver
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        labelColor: AppTheme.primaryDark,
                        unselectedLabelColor: AppTheme.textSecondary,
                        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        dividerColor: Colors.transparent,
                        tabs: [
                          Tab(
                            icon: const Icon(Icons.drive_eta_outlined, size: 18),
                            text: 'Offered (${offeredRides.length})',
                          ),
                          Tab(
                            icon: const Icon(Icons.bookmark_outline_rounded, size: 18),
                            text: 'Booked (${userBookings.length})',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Expanded TabBarView for Driver
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildOfferedList(offeredRides, rideProvider),
                    _buildBookedList(userBookings, bookingProvider),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBookedList(List<BookingModel> userBookings, BookingProvider bookingProvider) {
    if (userBookings.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppTheme.secondary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.bookmark_border_rounded, size: 40, color: AppTheme.secondary),
              ),
              const SizedBox(height: 16),
              const Text(
                'No Booked Trips Yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                'Search for available carpools under "Find Rides" and reserve a seat.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      itemCount: userBookings.length,
      itemBuilder: (context, index) {
        final booking = userBookings[index];
        final dateStr = DateFormat('EEE, d MMM • h:mm a').format(booking.departureTime);

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    dateStr,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: booking.status == 'confirmed'
                          ? const Color(0xFFFEF3C7)
                          : booking.status == 'in_progress'
                              ? const Color(0xFFDBEAFE)
                              : booking.status == 'completed'
                                  ? AppTheme.success.withValues(alpha: 0.12)
                                  : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      booking.status == 'in_progress' ? 'IN PROGRESS' : booking.status.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: booking.status == 'confirmed'
                            ? const Color(0xFFB45309)
                            : booking.status == 'in_progress'
                                ? const Color(0xFF1D4ED8)
                                : booking.status == 'completed'
                                    ? AppTheme.success
                                    : Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${booking.originCity} ➔ ${booking.destinationCity}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Driver: ${booking.driverName} • ${booking.seatsBooked} Seat(s)',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),

              // OTP VERIFICATION CARD
              if (booking.status == 'confirmed') ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFEF3C7), Color(0xFFFDE68A)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: const Icon(Icons.key_rounded, size: 18, color: Color(0xFFB45309)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'RIDE START OTP',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFB45309), letterSpacing: 0.5),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              booking.otp,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 3, color: Color(0xFF78350F)),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Share at Pickup',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (booking.status == 'in_progress') ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.directions_car_filled_rounded, color: Color(0xFF1D4ED8), size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Trip in progress • OTP Verified. Enjoy your ride!',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF1E40AF)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const Divider(height: 22, color: Color(0xFFF1F5F9)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Fuel Contribution: ₹${booking.totalPrice.toStringAsFixed(0)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppTheme.textPrimary),
                  ),
                  if (booking.rating != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                          const SizedBox(width: 4),
                          Text(
                            '${booking.rating!.toStringAsFixed(1)} Rated',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              // OpenStreetMap Live View Button
              InkWell(
                onTap: () => _showOsmMapModal(context, booking),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDFA),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF99F6E4)),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.map_rounded, size: 16, color: Color(0xFF0F766E)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'View Pickup & Drop Points on OpenStreetMap',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F766E),
                          ),
                        ),
                      ),
                      Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF0F766E)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // 1. COMPLETED: Rating is strictly allowed ONLY after trip is completed!
                  if (booking.status == 'completed') ...[
                    if (booking.rating == null)
                      ElevatedButton.icon(
                        onPressed: () => _showRatingDialog(context, booking),
                        icon: const Icon(Icons.star_rounded, size: 18, color: Colors.white),
                        label: const Text('⭐ Rate Trip & Driver'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                  ]
                  // 2. IN_PROGRESS: Passenger can mark trip completed upon arriving
                  else if (booking.status == 'in_progress') ...[
                    ElevatedButton.icon(
                      onPressed: () async {
                        await bookingProvider.completeBooking(booking.bookingId);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Trip marked as completed! Rating is now unlocked.'),
                              backgroundColor: AppTheme.success,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                      label: const Text('Mark Arrived / Completed'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ]
                  // 3. CONFIRMED: Rating is strictly locked! Only cancellation allowed.
                  else if (booking.status == 'confirmed') ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.lock_clock_rounded, size: 14, color: AppTheme.textSecondary),
                          SizedBox(width: 4),
                          Text(
                            'Rating unlocks after trip completion',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () {
                        bookingProvider.cancelBooking(booking.bookingId);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Booking cancelled.')),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        foregroundColor: AppTheme.error,
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Cancel Trip'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOfferedList(List<RideModel> offeredRides, RideProvider rideProvider) {
    if (offeredRides.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.add_road_rounded, size: 40, color: AppTheme.primary),
              ),
              const SizedBox(height: 16),
              const Text(
                'No Rides Published Yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                'Publish empty seats under "Offer a Ride" to start carpooling and splitting costs.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      itemCount: offeredRides.length,
      itemBuilder: (context, index) {
        final ride = offeredRides[index];
        final dateStr = DateFormat('EEE, d MMM • h:mm a').format(ride.departureTime);

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    dateStr,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: AppTheme.primaryGradient,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '₹${ride.pricePerSeat.toStringAsFixed(0)} / seat',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${ride.originCity} ➔ ${ride.destinationCity}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Pickup: ${ride.pickupPoint} • Drop: ${ride.dropPoint}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const Divider(height: 22, color: Color(0xFFF1F5F9)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${ride.availableSeats} of ${ride.totalSeats} seats remaining',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: ride.availableSeats > 0 ? AppTheme.success : AppTheme.error,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      ride.status.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.secondary,
                      ),
                    ),
                  ),
                ],
              ),

              // Passenger Bookings Section
              _BookingsForRideWidget(rideId: ride.rideId),

              // DRIVER TRIP LIFECYCLE CONTROLS
              const SizedBox(height: 12),
              if (ride.status == 'completed')
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.success.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Trip Completed • Passenger Ratings Unlocked',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppTheme.success),
                      ),
                    ],
                  ),
                )
              else if (ride.status == 'scheduled')
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      await rideProvider.updateRideStatus(ride.rideId, 'ongoing');
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Trip marked as ongoing! Passengers can now be verified via OTP.'),
                            backgroundColor: AppTheme.primary,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 20, color: Colors.white),
                    label: const Text('Start Trip', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                  ),
                )
              else if (ride.status == 'ongoing')
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _showCompleteRideDialog(context, ride),
                    icon: const Icon(Icons.flag_rounded, size: 20, color: Colors.white),
                    label: const Text('Mark Completed', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.success,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                  ),
                ),

              const SizedBox(height: 10),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        title: const Text('Delete this Ride?', style: TextStyle(fontWeight: FontWeight.w800)),
                        content: Text('Remove trip from ${ride.originCity} to ${ride.destinationCity} from Cloud Firestore?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Keep Ride'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await rideProvider.deleteRide(ride.rideId);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Ride deleted successfully.')),
                                );
                              }
                            },
                            child: const Text('Delete Ride'),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.error, size: 18),
                  label: const Text('Delete Ride', style: TextStyle(color: AppTheme.error, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Widget that fetches and displays passengers who booked a specific ride
class _BookingsForRideWidget extends StatefulWidget {
  final String rideId;
  const _BookingsForRideWidget({required this.rideId});

  @override
  State<_BookingsForRideWidget> createState() => _BookingsForRideWidgetState();
}

class _BookingsForRideWidgetState extends State<_BookingsForRideWidget> {
  bool _expanded = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<BookingProvider>().loadBookingsForRide(widget.rideId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bookingProvider = context.watch<BookingProvider>();
    final bookings = bookingProvider.getBookingsForRide(widget.rideId);

    if (bookings.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Icon(Icons.person_outline_rounded, size: 16, color: Colors.grey.shade500),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'No passengers booked yet • Real-time live sync',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
                ),
              ),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: AppTheme.success,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.people_alt_rounded, size: 18, color: AppTheme.primary),
                const SizedBox(width: 8),
                Text(
                  '${bookings.length} Passenger${bookings.length > 1 ? 's' : ''} Reserved',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppTheme.primaryDark,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.success.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'LIVE',
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: AppTheme.success),
                  ),
                ),
                const Spacer(),
                Icon(
                  _expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                  color: AppTheme.primary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          ...bookings.map((b) => Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: AppTheme.secondary.withValues(alpha: 0.15),
                      child: Text(
                        b.passengerName.isNotEmpty ? b.passengerName[0].toUpperCase() : 'P',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: AppTheme.secondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.passengerName,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          Text(
                            '${b.passengerPhone} • ${b.seatsBooked} seat(s)',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    if (b.status == 'confirmed')
                      ElevatedButton.icon(
                        onPressed: () {
                          final myTrips = context.findAncestorStateOfType<_MyTripsScreenState>();
                          if (myTrips != null) {
                            myTrips._showVerifyOtpDialog(context, b, () {
                              context.read<BookingProvider>().loadBookingsForRide(widget.rideId);
                            });
                          }
                        },
                        icon: const Icon(Icons.key_rounded, size: 13, color: Colors.white),
                        label: const Text('Verify OTP', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD97706),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      )
                    else if (b.status == 'in_progress')
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDBEAFE),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.check_rounded, size: 12, color: Color(0xFF1D4ED8)),
                            SizedBox(width: 4),
                            Text('ONBOARD', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8))),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: b.status == 'completed'
                              ? AppTheme.success.withValues(alpha: 0.12)
                              : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          b.status.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: b.status == 'completed' ? AppTheme.success : Colors.grey.shade700,
                          ),
                        ),
                      ),
                    if (b.rating != null) ...[
                      const SizedBox(width: 8),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                          Text(
                            b.rating!.toStringAsFixed(1),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              )),
      ],
    );
  }
}
