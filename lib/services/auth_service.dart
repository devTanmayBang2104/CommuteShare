import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/platform_storage.dart';
import '../models/user_model.dart';
import 'mock_data.dart';

class AuthService {
  static const bool defaultAllowDemoAuth = bool.fromEnvironment(
    'ENABLE_DEMO_AUTH',
    defaultValue: false,
  );

  final FirebaseAuth? firebaseAuth;
  final FirebaseFirestore? firestore;
  final bool allowDemoAuth;

  UserModel _currentUser = MockData.defaultUser;
  bool _isLoggedIn = false;

  AuthService({
    this.firebaseAuth,
    this.firestore,
    bool? allowDemoAuth,
  }) : allowDemoAuth = allowDemoAuth ?? defaultAllowDemoAuth;

  UserModel get currentUser => _currentUser;
  bool get isLoggedIn => _isLoggedIn;

  /// Restores session authoritatively from [FirebaseAuth.currentUser] + Firestore `users/{uid}`.
  /// Never synthesizes a logged-in session from local storage alone unless [allowDemoAuth] is enabled.
  Future<void> initSession() async {
    try {
      final auth = firebaseAuth;
      final db = firestore;

      if (auth != null) {
        final fbUser = auth.currentUser;
        if (fbUser == null) {
          await _clearLocalSessionStorage();
          _isLoggedIn = false;
          return;
        }

        UserModel? loaded;
        if (db != null) {
          try {
            final doc = await db.collection('users').doc(fbUser.uid).get();
            if (doc.exists && doc.data() != null) {
              loaded = UserModel.fromMap(doc.data()!, docId: doc.id);
            }
          } catch (e) {
            debugPrint('Firestore fetch user error in initSession: $e');
          }
        }

        _currentUser = loaded ??
            UserModel(
              uid: fbUser.uid,
              fullName: fbUser.displayName ?? '',
              email: fbUser.email ?? '',
              phone: fbUser.phoneNumber ?? '',
              userRole: 'passenger',
              createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
            );
        _isLoggedIn = true;
        await _persistSession();
        return;
      }

      if (!allowDemoAuth) {
        _isLoggedIn = false;
        return;
      }

      if (kIsWeb) {
        final loggedIn = PlatformStorage.getItem('cs_logged_in') == 'true';
        final uid = PlatformStorage.getItem('cs_uid') ?? '';
        final email = PlatformStorage.getItem('cs_email') ?? '';
        if (loggedIn && uid.isNotEmpty && email.isNotEmpty) {
          _currentUser = UserModel(
            uid: uid,
            fullName: PlatformStorage.getItem('cs_name') ?? email,
            email: email,
            phone: PlatformStorage.getItem('cs_phone') ?? '',
            userRole: PlatformStorage.getItem('cs_role') ?? 'passenger',
            carModel: PlatformStorage.getItem('cs_car'),
            carPlate: PlatformStorage.getItem('cs_plate'),
            rating: 5.0,
            totalRides: int.tryParse(PlatformStorage.getItem('cs_rides') ?? '0') ?? 0,
            createdAt: DateTime.now(),
          );
          _isLoggedIn = true;
        }
      } else {
        final prefs = await SharedPreferences.getInstance();
        final loggedIn = prefs.getBool('is_logged_in') ?? false;
        final uid = prefs.getString('user_uid') ?? '';
        final email = prefs.getString('user_email') ?? '';
        if (loggedIn && uid.isNotEmpty && email.isNotEmpty) {
          _currentUser = UserModel(
            uid: uid,
            fullName: prefs.getString('user_name') ?? email,
            email: email,
            phone: prefs.getString('user_phone') ?? '',
            userRole: prefs.getString('user_role') ?? 'passenger',
            carModel: prefs.getString('user_car'),
            carPlate: prefs.getString('user_plate'),
            rating: prefs.getDouble('user_rating') ?? 5.0,
            totalRides: prefs.getInt('user_rides') ?? 0,
            createdAt: DateTime.now(),
          );
          _isLoggedIn = true;
        }
      }
    } catch (e) {
      debugPrint('initSession error: $e');
    }
  }

  Future<void> _clearLocalSessionStorage() async {
    if (kIsWeb) {
      for (final key in [
        'cs_logged_in',
        'cs_uid',
        'cs_name',
        'cs_email',
        'cs_phone',
        'cs_role',
        'cs_car',
        'cs_plate',
        'cs_rides',
      ]) {
        PlatformStorage.removeItem(key);
      }
    } else {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('is_logged_in');
      await prefs.remove('user_uid');
    }
  }

  Future<void> _persistSession() async {
    try {
      if (kIsWeb) {
        PlatformStorage.setItem('cs_logged_in', 'true');
        PlatformStorage.setItem('cs_uid', _currentUser.uid);
        PlatformStorage.setItem('cs_name', _currentUser.fullName);
        PlatformStorage.setItem('cs_email', _currentUser.email);
        PlatformStorage.setItem('cs_phone', _currentUser.phone);
        PlatformStorage.setItem('cs_role', _currentUser.userRole);
        if (_currentUser.carModel != null) {
          PlatformStorage.setItem('cs_car', _currentUser.carModel!);
        } else {
          PlatformStorage.removeItem('cs_car');
        }
        if (_currentUser.carPlate != null) {
          PlatformStorage.setItem('cs_plate', _currentUser.carPlate!);
        } else {
          PlatformStorage.removeItem('cs_plate');
        }
        PlatformStorage.setItem('cs_rides', _currentUser.totalRides.toString());
        debugPrint('Session persisted to web storage: ${_currentUser.fullName}');
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('is_logged_in', true);
        await prefs.setString('user_uid', _currentUser.uid);
        await prefs.setString('user_name', _currentUser.fullName);
        await prefs.setString('user_email', _currentUser.email);
        await prefs.setString('user_phone', _currentUser.phone);
        await prefs.setString('user_role', _currentUser.userRole);
        if (_currentUser.carModel != null) {
          await prefs.setString('user_car', _currentUser.carModel!);
        } else {
          await prefs.remove('user_car');
        }
        if (_currentUser.carPlate != null) {
          await prefs.setString('user_plate', _currentUser.carPlate!);
        } else {
          await prefs.remove('user_plate');
        }
        await prefs.setDouble('user_rating', _currentUser.rating);
        await prefs.setInt('user_rides', _currentUser.totalRides);
      }
    } catch (e) {
      debugPrint('_persistSession error: $e');
    }
  }

  Future<UserModel?> signInWithEmail(String email, String password) async {
    final auth = firebaseAuth;
    final db = firestore;

    // 1. STRICT REAL FIREBASE AUTHENTICATION (When running live in web/app)
    if (auth != null) {
      try {
        final credential = await auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final user = credential.user;
        if (user != null) {
          if (db != null) {
            try {
              final doc = await db.collection('users').doc(user.uid).get();
              if (doc.exists && doc.data() != null) {
                _currentUser = UserModel.fromMap(doc.data()!, docId: doc.id);
                _isLoggedIn = true;
                await _persistSession();
                return _currentUser;
              }
            } catch (e) {
              debugPrint('Firestore fetch user error: $e');
            }
          }
          final isDriver = email.toLowerCase().contains('driver') || email.toLowerCase().contains('tanmay');
          _currentUser = UserModel(
            uid: user.uid,
            fullName: user.displayName ?? (isDriver ? 'Tanmay Bange' : 'Rahul Sharma'),
            email: user.email ?? email.trim(),
            phone: user.phoneNumber ?? (isDriver ? '+91 9876543210' : '+91 9123456780'),
            userRole: isDriver ? 'driver' : 'passenger',
            carModel: isDriver ? 'Honda City (MH-01-AB-1234)' : null,
            carPlate: isDriver ? 'MH-01-AB-1234' : null,
            rating: isDriver ? 4.9 : 5.0,
            totalRides: isDriver ? 10 : 8,
            createdAt: DateTime.now().subtract(const Duration(days: 30)),
          );
          _isLoggedIn = true;
          await _persistSession();
          return _currentUser;
        }
        return null;
      } on FirebaseAuthException catch (e) {
        debugPrint('Firebase Authentication Failed: [${e.code}] ${e.message}');
        return null; // STRICT: Reject invalid credentials from Firebase!
      } catch (e) {
        debugPrint('Authentication Exception: $e');
        return null; // STRICT: Reject on any auth error!
      }
    }

    // 2. EXPLICIT DEMO AUTH ONLY (--dart-define=ENABLE_DEMO_AUTH=true or allowDemoAuth: true)
    if (!allowDemoAuth || password.trim().isEmpty) return null;
    if (email.contains('customer') || email.contains('passenger')) {
      return await quickLoginCustomer();
    }
    if (email.contains('driver') || email.contains('tanmay')) {
      return await quickLoginDriver();
    }

    return null; // STRICT: Reject unknown credentials even in demo mode!
  }

  Future<UserModel> quickLoginCustomer() async {
    if (!allowDemoAuth) {
      throw StateError(
        'Demo accounts are disabled. Enable via --dart-define=ENABLE_DEMO_AUTH=true.',
      );
    }
    _currentUser = UserModel(
      uid: '4lkCxfH7aGYVKKbzlwVu08jwJIk2',
      fullName: 'Rahul Sharma',
      email: 'rahul.passenger@vjti.ac.in',
      phone: '+91 9123456780',
      userRole: 'passenger',
      carModel: null,
      carPlate: null,
      rating: 5.0,
      totalRides: 0,
      createdAt: DateTime.now().subtract(const Duration(days: 15)),
    );
    _isLoggedIn = true;
    await _persistSession();
    return _currentUser;
  }

  Future<UserModel> quickLoginDriver() async {
    if (!allowDemoAuth) {
      throw StateError(
        'Demo accounts are disabled. Enable via --dart-define=ENABLE_DEMO_AUTH=true.',
      );
    }
    _currentUser = UserModel(
      uid: 'ySR3l4KYs2NgUKC4NmmPymINnce2',
      fullName: 'Tanmay Bange',
      email: 'tanmay.driver@vjti.ac.in',
      phone: '+91 9876543210',
      userRole: 'driver',
      carModel: 'Honda City (MH-01-AB-1234)',
      carPlate: 'MH-01-AB-1234',
      rating: 0.0,
      totalRides: 0,
      createdAt: DateTime.now().subtract(const Duration(days: 45)),
    );
    _isLoggedIn = true;
    await _persistSession();
    return _currentUser;
  }

  Future<UserModel?> registerUser({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    String userRole = 'passenger',
    String? carModel,
    String? carPlate,
  }) async {
    final auth = firebaseAuth;
    final db = firestore;

    if (auth != null) {
      try {
        final credential = await auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final user = credential.user;
        if (user != null) {
          final newUser = UserModel(
            uid: user.uid,
            fullName: fullName,
            email: email.trim(),
            phone: phone,
            userRole: userRole,
            carModel: carModel,
            carPlate: carPlate,
            createdAt: DateTime.now(),
          );
          if (db != null) {
            try {
              await db.collection('users').doc(newUser.uid).set(newUser.toMap());
            } catch (e) {
              debugPrint('Firestore set user error: $e');
            }
          }
          _currentUser = newUser;
          _isLoggedIn = true;
          await _persistSession();
          return _currentUser;
        }
        return null;
      } on FirebaseAuthException catch (e) {
        debugPrint('Firebase createUser error: ${e.code} - ${e.message}');
        return null; // STRICT: Reject failed registration in Firebase!
      } catch (e) {
        debugPrint('Registration error: $e');
        return null;
      }
    }

    // Fallback ONLY when explicit demo/test auth is enabled without Firebase SDK
    if (!allowDemoAuth) return null;
    _currentUser = UserModel(
      uid: 'user_${DateTime.now().millisecondsSinceEpoch}',
      fullName: fullName,
      email: email,
      phone: phone,
      userRole: userRole,
      carModel: carModel,
      carPlate: carPlate,
      createdAt: DateTime.now(),
    );
    _isLoggedIn = true;
    await _persistSession();
    return _currentUser;
  }

  Future<UserModel> updateProfile({
    required String fullName,
    required String phone,
    required String userRole,
    String? carModel,
    String? carPlate,
  }) async {
    final db = firestore;
    try {
      if (db != null && _currentUser.uid.isNotEmpty) {
        await db.collection('users').doc(_currentUser.uid).update({
          'fullName': fullName,
          'phone': phone,
          'userRole': userRole,
          'carModel': carModel,
          'carPlate': carPlate,
        });
      }
    } catch (_) {}

    final isPassenger = userRole == 'passenger';
    _currentUser = _currentUser.copyWith(
      fullName: fullName,
      phone: phone,
      userRole: userRole,
      carModel: isPassenger ? null : carModel,
      clearCarModel: isPassenger,
      carPlate: isPassenger ? null : carPlate,
      clearCarPlate: isPassenger,
    );
    await _persistSession();
    return _currentUser;
  }

  Future<void> signOut() async {
    final auth = firebaseAuth;
    try {
      if (auth != null) {
        await auth.signOut();
      }
      if (kIsWeb) {
        PlatformStorage.removeItem('cs_logged_in');
        PlatformStorage.removeItem('cs_uid');
        PlatformStorage.removeItem('cs_name');
        PlatformStorage.removeItem('cs_email');
        PlatformStorage.removeItem('cs_phone');
        PlatformStorage.removeItem('cs_role');
        PlatformStorage.removeItem('cs_car');
        PlatformStorage.removeItem('cs_plate');
        PlatformStorage.removeItem('cs_rides');
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.clear();
      }
    } catch (_) {}
    _isLoggedIn = false;
  }
}
