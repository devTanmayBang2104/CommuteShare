import 'package:flutter/material.dart';
import '../../core/system_design.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../models/ride_model.dart';
import '../../models/booking_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/ride_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/osm_map_widget.dart';
import '../chat/chat_screen.dart';
import '../payment/fare_split_modal.dart';
import '../safety/sos_dialog.dart';
import '../../services/chat_service.dart';
import '../../services/fare_split_service.dart';
import '../../services/sos_service.dart';
import '../../widgets/interactive_cabin_seat_selector.dart';
import '../../widgets/ride_route_food_stops_card.dart';

class RideDetailScreen extends StatefulWidget {
  final RideModel ride;

  const RideDetailScreen({super.key, required this.ride});

  @override
  State<RideDetailScreen> createState() => _RideDetailScreenState();
}

class _RideDetailScreenState extends State<RideDetailScreen> {
  int _seatsToBook = 1;
  bool _isBooking = false;
  double? _driverAvgRating;
  int _driverRatingCount = 0;
  bool _loadingDriverRating = true;

  @override
  void initState() {
    super.initState();
    _seatsToBook = widget.ride.availableSeats > 0 ? 1 : 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDriverRating();
    });
  }

  Future<void> _loadDriverRating() async {
    try {
      final bookings = await context
          .read<BookingProvider>()
          .loadDriverBookings(widget.ride.driverId);
      final ratings = bookings
          .where((b) => b.rating != null && b.rating! > 0)
          .map((b) => b.rating!)
          .toList();
      if (mounted) {
        setState(() {
          _driverRatingCount = ratings.length;
          _driverAvgRating = ratings.isEmpty
              ? 0.0
              : (ratings.reduce((a, b) => a + b) / ratings.length);
          _loadingDriverRating = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingDriverRating = false);
    }
  }

  void _confirmBooking() async {
    if (_isBooking) return;

    final user = context.read<AuthProvider>().currentUser;
    final ride = widget.ride;

    // Check if user already booked this ride
    final bookingProvider = context.read<BookingProvider>();
    final alreadyBooked = bookingProvider.userBookings.any(
      (b) => b.rideId == ride.rideId && b.status == 'confirmed',
    );
    if (alreadyBooked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You already have an active booking for this carpool. View it in My Bookings.'),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    setState(() => _isBooking = true);

    final idempotencyKey = IdempotencyManager.generateKey();

    final draftBooking = BookingModel(
      bookingId: const Uuid().v4(),
      rideId: ride.rideId,
      driverId: ride.driverId,
      passengerId: user.uid,
      passengerName: user.fullName,
      passengerPhone: user.phone,
      driverName: ride.driverName,
      originCity: ride.originCity,
      destinationCity: ride.destinationCity,
      departureTime: ride.departureTime,
      seatsBooked: _seatsToBook,
      totalPrice: _seatsToBook * ride.pricePerSeat,
      status: 'confirmed',
      bookedAt: DateTime.now(),
    );

    final confirmedBooking = await context
        .read<BookingProvider>()
        .createBookingAtomic(draftBooking, idempotencyKey: idempotencyKey);
    if (!mounted) return;

    final bookingOk = confirmedBooking != null;
    bool seatOk = false;
    if (bookingOk) {
      if (bookingProvider.usesServerAtomicBooking) {
        // Seats were decremented server-side inside `createBookingAtomic`.
        await context.read<RideProvider>().loadRides();
        seatOk = true;
      } else {
        seatOk = await context.read<RideProvider>().bookSeats(ride.rideId, _seatsToBook);
      }
    }
    if (!mounted) return;

    setState(() => _isBooking = false);

    if (mounted && (!bookingOk || !seatOk)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not complete seat reservation. Seats may no longer be available.'),
          backgroundColor: AppTheme.error,
        ),
      );
      return;
    }

    if (mounted && confirmedBooking != null && seatOk) {
      final issuedOtp = confirmedBooking.otp;
      final confirmedTotal = confirmedBooking.totalPrice;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: const [
              Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 30),
              SizedBox(width: 10),
              Text('Booking Confirmed!', style: TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('You have successfully reserved $_seatsToBook seat(s) with ${ride.driverName}.'),
              const SizedBox(height: 12),
              // OTP Banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  gradient: AppTheme.amberGradient,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: AppTheme.amberGlowShadow,
                  border: Border.all(color: Colors.amber.shade400, width: 1.2),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.key_rounded, color: Color(0xFFB45309), size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ONE-TIME RIDE START OTP',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                              color: Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            issuedOtp,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 5,
                              color: Color(0xFF78350F),
                              fontFamily: 'monospace',
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Share this OTP with your driver at pickup to begin the trip.',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Fuel Contribution:', style: TextStyle(fontWeight: FontWeight.w600)),
                    Text(
                      '₹${confirmedTotal.toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: AppTheme.primaryDark),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Trip has been added to My Bookings. Rating unlocks once trip completes.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              child: const Text('View in My Bookings'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ride = widget.ride;
    final dateFormat = DateFormat('EEEE, d MMMM yyyy • h:mm a');
    final formattedTime = dateFormat.format(ride.departureTime);
    final totalPrice = _seatsToBook * ride.pricePerSeat;
    final currentUser = context.read<AuthProvider>().currentUser;
    final isOwnRide = ride.driverId == currentUser.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Ride Details', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date & Time Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      formattedTime,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Route Card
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
                  const Text(
                    'ROUTE INFORMATION',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textSecondary,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: AppTheme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primary.withValues(alpha: 0.4),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          Container(width: 2, height: 44, color: const Color(0xFFCBD5E1)),
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: AppTheme.secondary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.secondary.withValues(alpha: 0.4),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ride.originCity,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppTheme.textPrimary),
                            ),
                            Text(
                              'Pickup Point: ${ride.pickupPoint}',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              ride.destinationCity,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppTheme.textPrimary),
                            ),
                            Text(
                              'Drop Point: ${ride.dropPoint}',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // OpenStreetMap Interactive Pickup & Drop Locator
            OsmMapWidget(
              originCity: ride.originCity,
              destinationCity: ride.destinationCity,
              pickupPoint: ride.pickupPoint,
              dropPoint: ride.dropPoint,
              pickupLat: ride.pickupLat,
              pickupLon: ride.pickupLon,
              dropLat: ride.dropLat,
              dropLon: ride.dropLon,
              height: 280,
            ),
            const SizedBox(height: 16),

            // Driver & Vehicle Card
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
                  const Text(
                    'DRIVER & VEHICLE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textSecondary,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                        child: Text(
                          ride.driverName.isNotEmpty ? ride.driverName[0].toUpperCase() : 'D',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  ride.driverName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.verified, size: 16, color: AppTheme.secondary),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${ride.carModel} • Verified Driver',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.amber.shade200),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                            const SizedBox(width: 4),
                            Text(
                              _loadingDriverRating
                                  ? '...'
                                  : (_driverRatingCount == 0
                                      ? '0.0 (0)'
                                      : '${_driverAvgRating!.toStringAsFixed(1)} ($_driverRatingCount)'),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (ride.notes.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline_rounded, size: 16, color: AppTheme.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ride.notes,
                            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                  const SizedBox(height: 12),
                  // Advanced Feature Action Bar
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            if (currentUser.uid == ride.driverId) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('You are the driver of this ride. To chat with passengers, open My Trips > Passengers Reserved.'),
                                  backgroundColor: AppTheme.primary,
                                  duration: Duration(seconds: 4),
                                ),
                              );
                              return;
                            }
                            final chatRoomId = ChatService.instance.generateChatRoomId(
                              ride.rideId,
                              currentUser.uid,
                              ride.driverId,
                            );
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatScreen(
                                  chatRoomId: chatRoomId,
                                  currentUserId: currentUser.uid,
                                  currentUserName: currentUser.fullName,
                                  otherUserId: ride.driverId,
                                  otherUserName: ride.driverName,
                                  rideContext: '${ride.originCity} → ${ride.destinationCity}',
                                  chatService: ChatService.instance,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: AppTheme.primary),
                          label: const Text('Chat', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            side: const BorderSide(color: AppTheme.primary, width: 1.2),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            FareSplitModal.show(
                              context,
                              ride: ride,
                              currentUserId: currentUser.uid,
                              currentUserName: currentUser.fullName,
                              fareSplitService: FareSplitService.instance,
                            );
                          },
                          icon: const Icon(Icons.calculate_outlined, size: 16, color: AppTheme.secondary),
                          label: const Text('Fare Split', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.secondary)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            side: const BorderSide(color: AppTheme.secondary, width: 1.2),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () {
                          SosDialog.show(
                            context,
                            userId: currentUser.uid,
                            userName: currentUser.fullName,
                            rideId: ride.rideId,
                            latitude: ride.pickupLat,
                            longitude: ride.pickupLon,
                            sosService: SosService.instance,
                          );
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFCA5A5), width: 1.2),
                          ),
                          child: const Icon(Icons.emergency_rounded, size: 18, color: Color(0xFFDC2626)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Highway Pitstops & Food Stops along this Route (2,700 Real Maharashtra Eateries)
            RideRouteFoodStopsCard(
              originCity: ride.originCity,
              destinationCity: ride.destinationCity,
            ),
            const SizedBox(height: 16),

            // Interactive Cabin Seat Layout Selector
            InteractiveCabinSeatSelector(
              totalCapacity: ride.totalSeats,
              availableSeats: ride.availableSeats,
              pricePerSeat: ride.pricePerSeat,
              carModel: ride.carModel,
              driverName: ride.driverName,
              selectedSeatsCount: _seatsToBook,
              onSeatsChanged: (count, seatNames) {
                setState(() {
                  _seatsToBook = count;
                });
              },
            ),
            const SizedBox(height: 16),

            // Seat Selector & Price Breakdown
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: AppTheme.cardShadow,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Number of Seats',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          Text(
                            '${ride.availableSeats} available in this carpool',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton.filledTonal(
                            onPressed: _seatsToBook > 1
                                ? () => setState(() => _seatsToBook--)
                                : null,
                            icon: const Icon(Icons.remove, size: 18),
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFFF1F5F9),
                              foregroundColor: AppTheme.textPrimary,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              '$_seatsToBook',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: _seatsToBook < ride.availableSeats
                                ? () => setState(() => _seatsToBook++)
                                : null,
                            icon: const Icon(Icons.add, size: 18),
                            style: IconButton.styleFrom(
                              backgroundColor: AppTheme.primary.withValues(alpha: 0.12),
                              foregroundColor: AppTheme.primaryDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(height: 24, color: Color(0xFFF1F5F9)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Fuel Contribution:',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                          ),
                          Text(
                            '₹${ride.pricePerSeat.toStringAsFixed(0)} × $_seatsToBook seat${_seatsToBook > 1 ? 's' : ''}',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                      Text(
                        '₹${totalPrice.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // Book Button or Self-Ride Warning
            if (isOwnRide)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: Colors.amber.shade800),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'This is your own ride. You cannot book your own ride.',
                        style: TextStyle(
                          color: Colors.amber.shade900,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  gradient: (ride.availableSeats > 0 && !_isBooking)
                      ? AppTheme.electricTealGradient
                      : null,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: (ride.availableSeats > 0 && !_isBooking)
                      ? AppTheme.glowShadow
                      : null,
                ),
                child: ElevatedButton(
                  onPressed: (ride.availableSeats > 0 && !_isBooking) ? _confirmBooking : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isBooking
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                        )
                      : Text(
                          ride.availableSeats > 0
                              ? 'Book $_seatsToBook Seat${_seatsToBook > 1 ? 's' : ''} • ₹${totalPrice.toStringAsFixed(0)}'
                              : 'Fully Booked',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
