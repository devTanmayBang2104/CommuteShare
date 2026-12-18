import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:cloud_firestore/cloud_firestore.dart';

import 'services/auth_service.dart';
import 'services/ride_service.dart';
import 'services/booking_service.dart';
import 'providers/auth_provider.dart';
import 'providers/ride_provider.dart';
import 'providers/booking_provider.dart';
import 'screens/home_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/passenger/ride_detail_screen.dart';
import 'services/mock_data.dart';
import 'utils/platform_storage.dart';
import 'theme/app_theme.dart';
import 'core/system_design.dart';

const firebaseWebOptions = FirebaseOptions(
  apiKey: FirebaseConfig.apiKey,
  appId: FirebaseConfig.appId,
  messagingSenderId: FirebaseConfig.messagingSenderId,
  projectId: FirebaseConfig.projectId,
  storageBucket: FirebaseConfig.storageBucket,
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FirebaseAuth? firebaseAuth;
  FirebaseFirestore? firestore;

  try {
    await Firebase.initializeApp(
      options: kIsWeb ? firebaseWebOptions : null,
    );
    firebaseAuth = FirebaseAuth.instance;
    firestore = FirebaseFirestore.instance;
    debugPrint('Firebase successfully initialized.');
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
  }

  final authService = AuthService(firebaseAuth: firebaseAuth, firestore: firestore);
  await authService.initSession();
  final rideService = RideService(
    firestore: firestore,
    firebaseAuth: firebaseAuth,
  );
  final bookingService = BookingService(
    firestore: firestore,
    firebaseAuth: firebaseAuth,
  );
  await rideService.hydrateFromDisk();
  await bookingService.hydrateFromDisk();
  OutboxSyncCoordinator(
    rideService: rideService,
    bookingService: bookingService,
  ).start();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider(authService)),
        ChangeNotifierProvider(create: (_) => RideProvider(rideService)),
        ChangeNotifierProvider(create: (_) => BookingProvider(bookingService)),
      ],
      child: const CommuteShareApp(),
    ),
  );
}

class CommuteShareApp extends StatelessWidget {
  const CommuteShareApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return MaterialApp(
      title: 'CommuteShare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: auth.isLoggedIn
          ? (kIsWeb && PlatformStorage.getItem('cs_screen') == 'ride_detail'
              ? RideDetailScreen(ride: MockData.initialRides.first)
              : const HomeScreen())
          : (kIsWeb && PlatformStorage.getItem('cs_show_register') == 'true'
              ? const RegisterScreen()
              : const LoginScreen()),
    );
  }
}
