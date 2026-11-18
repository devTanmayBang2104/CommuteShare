import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import '../utils/platform_storage.dart';
import '../providers/auth_provider.dart';
import 'passenger/search_rides_screen.dart';
import 'driver/post_ride_screen.dart';
import 'trips/my_trips_screen.dart';
import 'profile/profile_screen.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      final savedTab = int.tryParse(PlatformStorage.getItem('cs_tab_index') ?? '0') ?? 0;
      _currentIndex = savedTab;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isCustomer = auth.currentUser.userRole == 'passenger';

    // Different screens for Customer vs Driver
    final List<Widget> screens = isCustomer
        ? const [
            SearchRidesScreen(),
            MyTripsScreen(),
            ProfileScreen(),
          ]
        : const [
            MyTripsScreen(),
            PostRideScreen(),
            SearchRidesScreen(),
            ProfileScreen(),
          ];

    // Ensure index doesn't exceed screen count on role toggle
    if (_currentIndex >= screens.length) {
      _currentIndex = 0;
    }

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
          if (kIsWeb) {
            PlatformStorage.setItem('cs_tab_index', index.toString());
          }
        },
        backgroundColor: Colors.white,
        elevation: 3,
        indicatorColor: isCustomer
            ? AppTheme.secondary.withValues(alpha: 0.15)
            : AppTheme.primary.withValues(alpha: 0.15),
        destinations: isCustomer
            ? const [
                NavigationDestination(
                  icon: Icon(Icons.search_outlined),
                  selectedIcon: Icon(Icons.search, color: AppTheme.secondary),
                  label: 'Find Rides',
                ),
                NavigationDestination(
                  icon: Icon(Icons.confirmation_num_outlined),
                  selectedIcon: Icon(Icons.confirmation_num, color: AppTheme.secondary),
                  label: 'My Bookings',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person, color: AppTheme.secondary),
                  label: 'Passenger Profile',
                ),
              ]
            : const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard, color: AppTheme.primary),
                  label: 'Driver Trips',
                ),
                NavigationDestination(
                  icon: Icon(Icons.add_circle_outline),
                  selectedIcon: Icon(Icons.add_circle, color: AppTheme.primary),
                  label: 'Post Ride',
                ),
                NavigationDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore, color: AppTheme.primary),
                  label: 'All Rides',
                ),
                NavigationDestination(
                  icon: Icon(Icons.drive_eta_outlined),
                  selectedIcon: Icon(Icons.drive_eta, color: AppTheme.primary),
                  label: 'Driver Profile',
                ),
              ],
      ),
    );
  }
}
