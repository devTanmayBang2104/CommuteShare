import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:commute_share/main.dart';
import 'package:commute_share/providers/auth_provider.dart';
import 'package:commute_share/providers/booking_provider.dart';
import 'package:commute_share/providers/ride_provider.dart';
import 'package:commute_share/screens/auth/login_screen.dart';
import 'package:commute_share/screens/home_screen.dart';
import 'package:commute_share/services/auth_service.dart';
import 'package:commute_share/services/booking_service.dart';
import 'package:commute_share/services/ride_service.dart';

Widget _buildTestApp({
  required AuthService authService,
  required RideService rideService,
  required BookingService bookingService,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider(authService)),
      ChangeNotifierProvider(create: (_) => RideProvider(rideService)),
      ChangeNotifierProvider(create: (_) => BookingProvider(bookingService)),
    ],
    child: const CommuteShareApp(),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('CommuteShareApp renders LoginScreen when signed out',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final authService = AuthService(allowDemoAuth: true);
    final rideService = RideService(enableRemoteRest: false);
    final bookingService = BookingService(enableRemoteRest: false);

    await tester.pumpWidget(
      _buildTestApp(
        authService: authService,
        rideService: rideService,
        bookingService: bookingService,
      ),
    );
    await tester.pump();

    expect(find.byType(CommuteShareApp), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('CommuteShare'), findsOneWidget);
  });

  testWidgets('Signing in transitions CommuteShareApp to HomeScreen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final authService = AuthService(allowDemoAuth: true);
    await authService.signInWithEmail(
      'rahul.passenger@vjti.ac.in',
      'password123',
    );
    final rideService = RideService(enableRemoteRest: false);
    final bookingService = BookingService(enableRemoteRest: false);

    await tester.pumpWidget(
      _buildTestApp(
        authService: authService,
        rideService: rideService,
        bookingService: bookingService,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });
}
