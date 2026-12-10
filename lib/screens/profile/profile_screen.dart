import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../providers/ride_provider.dart';
import '../../theme/app_theme.dart';
import '../analytics/analytics_dashboard_modal.dart';
import '../../services/sos_service.dart';
import '../../services/fare_split_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final user = context.read<AuthProvider>().currentUser;
        context.read<RideProvider>().loadRides();
        if (user.userRole == 'driver') {
          context.read<BookingProvider>().loadDriverBookings(user.uid);
        } else {
          context.read<BookingProvider>().loadUserBookings(user.uid);
        }
      }
    });
  }

  void _showEditProfileDialog(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final user = auth.currentUser;

    final nameController = TextEditingController(text: user.fullName);
    final phoneController = TextEditingController(text: user.phone);
    final carController = TextEditingController(text: user.carModel ?? '');
    String selectedRole = user.userRole;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Edit Profile Details',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(color: Color(0xFFF1F5F9)),
                    const SizedBox(height: 12),

                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: phoneController,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),

                    const Text('Account Mode:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Passenger'),
                          selected: selectedRole == 'passenger',
                          onSelected: (val) {
                            if (val) setModalState(() => selectedRole = 'passenger');
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Driver'),
                          selected: selectedRole == 'driver',
                          onSelected: (val) {
                            if (val) setModalState(() => selectedRole = 'driver');
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    if (selectedRole == 'driver') ...[
                      TextField(
                        controller: carController,
                        decoration: const InputDecoration(
                          labelText: 'Car Model & Number Plate',
                          hintText: 'e.g. Honda City (MH-01-AB-1234)',
                          prefixIcon: Icon(Icons.directions_car_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () async {
                          await auth.updateProfile(
                            fullName: nameController.text.trim(),
                            phone: phoneController.text.trim(),
                            userRole: selectedRole,
                            carModel: selectedRole == 'passenger'
                                ? null
                                : carController.text.trim(),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Profile saved successfully!')),
                            );
                          }
                        },
                        child: const Text('Save Profile Changes'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    final rideProvider = context.watch<RideProvider>();
    final bookingProvider = context.watch<BookingProvider>();
    final isCustomer = user.userRole == 'passenger';

    // DYNAMIC METRICS FOR DRIVER
    final offeredRides = rideProvider.rides.where((r) => r.driverId == user.uid).toList();
    final driverBookings = bookingProvider.driverBookings;
    final fuelShared = driverBookings
        .where((b) => b.status != 'cancelled')
        .fold(0.0, (sum, b) => sum + b.totalPrice);
    final ratedBookings = driverBookings.where((b) => b.rating != null && b.rating! > 0).toList();
    final ratingCount = ratedBookings.length;
    final avgRating = ratingCount == 0
        ? 0.0
        : (ratedBookings.fold(0.0, (sum, b) => sum + b.rating!) / ratingCount);

    // DYNAMIC METRICS FOR CUSTOMER
    final userBookings = bookingProvider.userBookings.where((b) => b.status != 'cancelled').toList();
    final tripsBooked = userBookings.length;
    final totalSpent = userBookings.fold(0.0, (sum, b) => sum + b.totalPrice);
    final savedVsCabs = totalSpent * 0.4;
    final co2OffsetKg = tripsBooked * 6;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            child: Column(
              children: [
                // Header Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isCustomer ? 'Passenger Profile' : 'Driver Dashboard Profile',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _showEditProfileDialog(context),
                      icon: const Icon(Icons.edit_note_rounded, size: 20),
                      label: const Text('Edit Details', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // USER PROFILE CARD
                Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: AppTheme.cardShadow,
              ),
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          gradient: isCustomer ? AppTheme.secondaryGradient : AppTheme.primaryGradient,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 40,
                          backgroundColor: Colors.white,
                          child: Icon(
                            isCustomer ? Icons.person_rounded : Icons.drive_eta_rounded,
                            size: 44,
                            color: isCustomer ? AppTheme.secondary : AppTheme.primary,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _showEditProfileDialog(context),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: isCustomer ? AppTheme.secondary : AppTheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(Icons.edit, color: Colors.white, size: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    user.fullName,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppTheme.textPrimary, letterSpacing: -0.3),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user.email,
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.phone,
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: isCustomer
                          ? AppTheme.secondary.withValues(alpha: 0.12)
                          : AppTheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isCustomer ? AppTheme.secondary : AppTheme.primary,
                        width: 1.2,
                      ),
                    ),
                    child: Text(
                      isCustomer ? '👤 PASSENGER ACCOUNT' : '🚘 DRIVER ACCOUNT',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isCustomer ? AppTheme.secondary : AppTheme.primaryDark,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // DYNAMIC METRICS ROW
            if (isCustomer) ...[
              // CUSTOMER METRICS
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.confirmation_num_rounded,
                      iconColor: AppTheme.secondary,
                      title: '$tripsBooked',
                      subtitle: 'Trips Booked',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.savings_rounded,
                      iconColor: AppTheme.success,
                      title: '₹${savedVsCabs.toStringAsFixed(0)}',
                      subtitle: 'Saved vs Cabs',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.eco_rounded,
                      iconColor: Colors.teal,
                      title: '$co2OffsetKg kg',
                      subtitle: 'CO₂ Offset',
                    ),
                  ),
                ],
              ),
            ] else ...[
              // DRIVER METRICS
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.add_road_rounded,
                      iconColor: AppTheme.primary,
                      title: '${offeredRides.length}',
                      subtitle: 'Drives Offered',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.payments_rounded,
                      iconColor: AppTheme.success,
                      title: '₹${fuelShared.toStringAsFixed(0)}',
                      subtitle: 'Fuel Shared',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.star_rounded,
                      iconColor: Colors.amber,
                      title: ratingCount == 0
                          ? '0.0 ★ (0)'
                          : '${avgRating.toStringAsFixed(1)} ★ ($ratingCount)',
                      subtitle: 'Driver Rating',
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),

            // VEHICLE OR COMMUTER CARD
            if (!isCustomer) ...[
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
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.directions_car_rounded, color: AppTheme.primary, size: 24),
                      ),
                      title: const Text('Registered Vehicle', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      subtitle: Text(user.carModel ?? 'Honda City (MH-01-AB-1234)'),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text('Verified Car', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.primaryDark)),
                      ),
                    ),
                    const Divider(height: 18, color: Color(0xFFF1F5F9)),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.success.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.verified_user_rounded, color: AppTheme.success, size: 24),
                      ),
                      title: const Text('Driver Verification', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      subtitle: const Text('Driving License & Vehicle RC Verified'),
                      trailing: const Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // QUICK SWITCH MODE CARD
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isCustomer
                      ? [const Color(0xFFF0FDFA), Colors.white]
                      : [const Color(0xFFF0F9FF), Colors.white],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: AppTheme.cardShadow,
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (isCustomer ? AppTheme.primary : AppTheme.secondary).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isCustomer ? Icons.drive_eta_rounded : Icons.person_rounded,
                    color: isCustomer ? AppTheme.primary : AppTheme.secondary,
                    size: 24,
                  ),
                ),
                title: Text(
                  isCustomer ? 'Have a car? Switch to Driver Mode' : 'Want to ride? Switch to Passenger Mode',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                subtitle: Text(
                  isCustomer
                      ? 'Publish empty seats and split fuel costs'
                      : 'Search and reserve seats as a commuter',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.swap_horiz_rounded, size: 24),
                onTap: () {
                  final newRole = isCustomer ? 'driver' : 'passenger';
                  auth.updateProfile(
                    fullName: user.fullName,
                    phone: user.phone,
                    userRole: newRole,
                    carModel: newRole == 'driver' ? 'Honda City (MH-01-AB-1234)' : null,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Switched to ${newRole.toUpperCase()} mode!'),
                      backgroundColor: AppTheme.primaryDark,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // 1. ADVANCED FEATURE: MOBILITY & ECO IMPACT ANALYTICS DASHBOARD
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF14B8A6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.insights_rounded, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MOBILITY & ECO PORTFOLIO',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              'Impact Analytics Dashboard',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Track avoided vehicular CO₂, equivalent trees planted, highway fuel offsets, and completed ride metrics.',
                    style: TextStyle(fontSize: 12.5, color: Colors.white, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () {
                      final rides = context.read<RideProvider>().rides;
                      final bookings = isCustomer
                          ? context.read<BookingProvider>().userBookings
                          : context.read<BookingProvider>().driverBookings;

                      AnalyticsDashboardModal.show(
                        context,
                        rides: rides,
                        bookings: bookings,
                        userId: user.uid,
                        userName: user.fullName,
                        isDriver: !isCustomer,
                      );
                    },
                    icon: const Icon(Icons.bar_chart_rounded, size: 18, color: Color(0xFF0F766E)),
                    label: const Text('Open Analytics Dashboard', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF0F766E))),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0F766E),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 2. ADVANCED FEATURE: SOS EMERGENCY CONTACTS NETWORK
            _buildEmergencyContactsCard(context, user.uid),
            const SizedBox(height: 16),

            // 3. ADVANCED FEATURE: PAYMENT LEDGER & PEER FARE BALANCES
            _buildPaymentLedgerCard(context, user.uid),
            const SizedBox(height: 20),

            // SIGN OUT BUTTON
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () {
                  auth.signOut();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Signed out successfully.')),
                  );
                },
                icon: const Icon(Icons.logout_rounded, color: AppTheme.error, size: 18),
                label: const Text('Sign Out', style: TextStyle(color: AppTheme.error, fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    ),
  ),
);
}

  Widget _buildMetricCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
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
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [iconColor.withValues(alpha: 0.18), iconColor.withValues(alpha: 0.06)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: iconColor.withValues(alpha: 0.2)),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.textPrimary, letterSpacing: -0.3),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildEmergencyContactsCard(BuildContext context, String userId) {
    final contacts = SosService.instance.getContactsForUser(userId);

    return Container(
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.shield_rounded, color: Color(0xFFDC2626), size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Emergency Safety Network', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Text('SOS Alert & Live Telemetry Guardians', style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted)),
                    ],
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline_rounded, color: AppTheme.primary),
                tooltip: 'Add Guardian Contact',
                onPressed: () => _showAddContactDialog(context, userId),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (contacts.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.person_add_alt_1_rounded, size: 18, color: AppTheme.textMuted),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'No emergency contacts linked. Add trusted contacts to receive automated SMS/push during highway emergencies.',
                      style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.35),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _showAddContactDialog(context, userId),
                    child: const Text('Add Now', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ],
              ),
            )
          else
            ...contacts.map((c) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryLight,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.person_rounded, size: 16, color: AppTheme.primaryDark),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            Text('${c.phone} • ${c.relationship}', style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppTheme.textMuted),
                        onPressed: () {
                          setState(() {
                            SosService.instance.removeEmergencyContact(c.contactId);
                          });
                        },
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  Widget _buildPaymentLedgerCard(BuildContext context, String userId) {
    final ledger = FareSplitService.instance.getLedgerForUser(userId);

    return Container(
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
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.secondaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.account_balance_wallet_rounded, color: AppTheme.secondaryDark, size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Carpool Payment Ledger', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Text('Automated Peer-to-Peer Fare Settlements', style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total Settled', style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                        '₹${ledger.totalSettled.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF0F766E)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Pending Splits', style: TextStyle(fontSize: 11, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                        '${ledger.pendingCount} pending',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: ledger.pendingCount > 0 ? const Color(0xFFD97706) : AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAddContactDialog(BuildContext context, String userId) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final relCtrl = TextEditingController(text: 'Family / Friend');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Add Emergency Guardian', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Guardian Name', hintText: 'e.g. Ramesh Sharma'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              decoration: const InputDecoration(labelText: 'Phone Number', hintText: 'e.g. +91 9876543210'),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: relCtrl,
              decoration: const InputDecoration(labelText: 'Relationship', hintText: 'e.g. Parent, Friend, Colleague'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isNotEmpty && phoneCtrl.text.trim().isNotEmpty) {
                await SosService.instance.addEmergencyContact(
                  userId: userId,
                  name: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  relationship: relCtrl.text.trim().isEmpty ? 'Emergency Contact' : relCtrl.text.trim(),
                );
                if (mounted) setState(() {});
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Save Guardian'),
          ),
        ],
      ),
    );
  }
}
