import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import '../utils/platform_storage.dart';
import '../providers/auth_provider.dart';
import '../providers/ride_provider.dart';
import '../providers/booking_provider.dart';
import 'passenger/search_rides_screen.dart';
import 'driver/post_ride_screen.dart';
import 'trips/my_trips_screen.dart';
import 'profile/profile_screen.dart';
import 'chat/chat_screen.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ride_preferences_modal.dart';
import '../widgets/telemetry_tracking_modal.dart';
import '../widgets/driver_verification_modal.dart';
import '../widgets/dynamic_pricing_modal.dart';
import '../widgets/commuter_pass_modal.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  static const List<Widget> _screens = [
    SearchRidesScreen(),
    PostRideScreen(),
    MyTripsScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      final savedTab = int.tryParse(PlatformStorage.getItem('cs_tab_index') ?? '0') ?? 0;
      if (savedTab >= 0 && savedTab < _screens.length) {
        _currentIndex = savedTab;
      }
    }
  }

  void _onTabSelected(int index) {
    setState(() => _currentIndex = index);
    if (kIsWeb) {
      PlatformStorage.setItem('cs_tab_index', index.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    final isDriver = user.userRole == 'driver';
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 820;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(68),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: AppTheme.border, width: 1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 32 : 16,
                vertical: 8,
              ),
              child: Row(
                children: [
                  // App Brand Logo
                  InkWell(
                    onTap: () => _onTabSelected(0),
                    borderRadius: BorderRadius.circular(12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            gradient: AppTheme.primaryGradient,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primary.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.directions_car_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'CommuteShare',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.4,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: AppTheme.success,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Text(
                                  'Live Network',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Desktop Horizontal Navigation Links
                  if (isDesktop) ...[
                    const SizedBox(width: 24),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildDesktopNavLink(0, 'Find Rides', Icons.search_rounded),
                            const SizedBox(width: 8),
                            _buildDesktopNavLink(1, 'Offer a Ride', Icons.add_circle_outline_rounded),
                            const SizedBox(width: 8),
                            _buildDesktopNavLink(2, 'My Trips', Icons.confirmation_num_outlined),
                            const SizedBox(width: 8),
                            _buildDesktopNavLink(3, 'Profile', Icons.person_outline_rounded),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ] else
                    const Spacer(),

                  // Quick 1-Tap Role Switcher Pill
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildRolePillItem(
                          label: 'Passenger',
                          icon: Icons.person_rounded,
                          isSelected: !isDriver,
                          onTap: () {
                            if (isDriver) {
                              auth.switchRole('passenger');
                              context.read<RideProvider>().loadRides();
                              context.read<BookingProvider>().loadUserBookings(user.uid);
                            }
                          },
                        ),
                        _buildRolePillItem(
                          label: 'Driver',
                          icon: Icons.drive_eta_rounded,
                          isSelected: isDriver,
                          onTap: () {
                            if (!isDriver) {
                              auth.switchRole('driver');
                              context.read<RideProvider>().loadRides();
                              context.read<BookingProvider>().loadDriverBookings(user.uid);
                            }
                          },
                        ),
                      ],
                    ),
                  ),

                  // Advanced Services Menu
                  PopupMenuButton<String>(
                    key: const ValueKey('advanced_features_menu_btn'),
                    tooltip: 'Advanced Highway Features',
                    icon: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, size: 18, color: Color(0xFF7C3AED)),
                    ),
                    onSelected: (val) {
                      switch (val) {
                        case 'telemetry':
                          showDialog(context: context, builder: (_) => const TelemetryTrackingModal());
                          break;
                        case 'kyc':
                          showDialog(
                            context: context,
                            builder: (_) => DriverVerificationModal(
                              driverId: user.uid,
                              driverName: user.fullName,
                              isDriverOwner: user.userRole == 'driver',
                            ),
                          );
                          break;
                        case 'pricing':
                          showDialog(context: context, builder: (_) => const DynamicPricingModal());
                          break;
                        case 'commuter':
                          showDialog(context: context, builder: (_) => CommuterPassModal(userId: user.uid, userName: user.fullName));
                          break;
                        case 'preferences':
                          showDialog(context: context, builder: (_) => const RidePreferencesModal());
                          break;
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'telemetry',
                        child: Row(
                          children: [
                            Icon(Icons.satellite_alt_rounded, size: 18, color: AppTheme.primary),
                            SizedBox(width: 10),
                            Text('Live Telemetry & Geofence', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'kyc',
                        child: Row(
                          children: [
                            Icon(Icons.verified_user_rounded, size: 18, color: Color(0xFFFFA000)),
                            SizedBox(width: 10),
                            Text('Driver KYC & Trust Score', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'pricing',
                        child: Row(
                          children: [
                            Icon(Icons.currency_rupee_rounded, size: 18, color: AppTheme.accent),
                            SizedBox(width: 10),
                            Text('Surge & FASTag Toll Split', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'commuter',
                        child: Row(
                          children: [
                            Icon(Icons.confirmation_num_rounded, size: 18, color: Color(0xFF00897B)),
                            SizedBox(width: 10),
                            Text('Recurring Commuter Pass', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'preferences',
                        child: Row(
                          children: [
                            Icon(Icons.tune_rounded, size: 18, color: Color(0xFFEC4899)),
                            SizedBox(width: 10),
                            Text('Ride Comfort & Pink Pool', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ],
                  ),

                  IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: AppTheme.primary),
                    ),
                    tooltip: 'Messages & Chats',
                    onPressed: () => _showChatInboxModal(context, user.uid, user.fullName),
                  ),

                  const SizedBox(width: 10),

                  // User Avatar & Greeting
                  InkWell(
                    onTap: () => _onTabSelected(3),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: isDriver ? AppTheme.primaryLight : AppTheme.secondaryLight,
                            child: Text(
                              user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : 'U',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: isDriver ? AppTheme.primaryDark : AppTheme.secondaryDark,
                              ),
                            ),
                          ),
                          if (screenWidth > 600) ...[
                            const SizedBox(width: 8),
                            Text(
                              user.fullName.split(' ').first,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: isDesktop
          ? null
          : Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppTheme.border, width: 1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: NavigationBar(
                selectedIndex: _currentIndex,
                onDestinationSelected: _onTabSelected,
                backgroundColor: Colors.white,
                elevation: 0,
                indicatorColor: isDriver
                    ? AppTheme.primary.withValues(alpha: 0.15)
                    : AppTheme.secondary.withValues(alpha: 0.15),
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.search_rounded),
                    selectedIcon: Icon(Icons.search_rounded, color: AppTheme.primary),
                    label: 'Find Rides',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.add_circle_outline_rounded),
                    selectedIcon: Icon(Icons.add_circle_rounded, color: AppTheme.primary),
                    label: 'Offer Ride',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.confirmation_num_outlined),
                    selectedIcon: Icon(Icons.confirmation_num_rounded,
                        color: isDriver ? AppTheme.primary : AppTheme.secondary),
                    label: 'My Trips',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded, color: AppTheme.primary),
                    label: 'Profile',
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildDesktopNavLink(int index, String label, IconData icon) {
    final isSelected = _currentIndex == index;
    return InkWell(
      onTap: () => _onTabSelected(index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF1F5F9) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? AppTheme.primary : AppTheme.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? AppTheme.primaryDark : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRolePillItem({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? AppTheme.primary : AppTheme.textMuted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? AppTheme.textPrimary : AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showChatInboxModal(BuildContext context, String currentUserId, String currentUserName) {
    final rooms = ChatService.instance.getChatRoomsForUser(currentUserId);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.65,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: AppTheme.electricTealGradient,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.chat_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ride Conversations',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
                        ),
                        Text(
                          'Real-time in-app driver & passenger messaging',
                          style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: rooms.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.chat_bubble_outline_rounded, size: 48, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          const Text(
                            'No Active Conversations Yet',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              'Find any ride or booking and tap "Chat with Driver" to message in real time without refreshing.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: rooms.length,
                      separatorBuilder: (c, i) => const Divider(height: 1, indent: 70),
                      itemBuilder: (ctx, idx) {
                        final room = rooms[idx];
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 22,
                            backgroundColor: AppTheme.primaryLight,
                            child: Text(
                              (room['otherUserName'] as String? ?? 'U').isNotEmpty
                                  ? (room['otherUserName'] as String)[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primaryDark),
                            ),
                          ),
                          title: Text(
                            room['otherUserName'] as String? ?? 'Ride Partner',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          subtitle: Text(
                            room['lastMessage'] as String? ?? 'Tap to open conversation',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatScreen(
                                  chatRoomId: room['chatRoomId'] as String,
                                  currentUserId: currentUserId,
                                  currentUserName: currentUserName,
                                  otherUserId: room['otherUserId'] as String? ?? '',
                                  otherUserName: room['otherUserName'] as String? ?? 'Ride Partner',
                                  rideContext: 'Commute Ride Chat',
                                  chatService: ChatService.instance,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
