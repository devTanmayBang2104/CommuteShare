import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/platform_storage.dart';
import '../models/user_model.dart';
import 'mock_data.dart';

class AuthService {
  final FirebaseAuth? firebaseAuth;
  final FirebaseFirestore? firestore;

  UserModel _currentUser = MockData.defaultUser;
  bool _isLoggedIn = false;

  AuthService({this.firebaseAuth, this.firestore});

  UserModel get currentUser => _currentUser;
  bool get isLoggedIn => _isLoggedIn;

  Future<void> initSession() async {
    try {
      if (kIsWeb) {
        final loggedIn = PlatformStorage.getItem('cs_logged_in') == 'true';
        if (loggedIn) {
          _currentUser = UserModel(
            uid: PlatformStorage.getItem('cs_uid') ?? 'saved_user',
            fullName: PlatformStorage.getItem('cs_name') ?? 'Saved User',
            email: PlatformStorage.getItem('cs_email') ?? 'user@vjti.ac.in',
            phone: PlatformStorage.getItem('cs_phone') ?? '+91 9876543210',
            userRole: PlatformStorage.getItem('cs_role') ?? 'passenger',
            carModel: PlatformStorage.getItem('cs_car'),
            carPlate: PlatformStorage.getItem('cs_plate'),
            rating: 5.0,
            totalRides: int.tryParse(PlatformStorage.getItem('cs_rides') ?? '0') ?? 0,
            createdAt: DateTime.now(),
          );
          _isLoggedIn = true;
          debugPrint('Session restored from web storage: ${_currentUser.fullName} (${_currentUser.userRole})');
        }
      } else {
        final prefs = await SharedPreferences.getInstance();
        final loggedIn = prefs.getBool('is_logged_in') ?? false;
        if (loggedIn) {
          _currentUser = UserModel(
            uid: prefs.getString('user_uid') ?? 'saved_user',
            fullName: prefs.getString('user_name') ?? 'Saved User',
            email: prefs.getString('user_email') ?? 'user@vjti.ac.in',
            phone: prefs.getString('user_phone') ?? '+91 9876543210',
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
    try {
      if (auth != null) {
        final credential = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = credential.user;
        if (user != null && db != null) {
          final doc = await db.collection('users').doc(user.uid).get();
          if (doc.exists && doc.data() != null) {
            _currentUser = UserModel.fromMap(doc.data()!, docId: doc.id);
            _isLoggedIn = true;
            await _persistSession();
            return _currentUser;
          }
        }
      }
    } catch (_) {}

    // Check if email matches customer demo or driver demo
    if (email.contains('customer') || email.contains('passenger')) {
      return await quickLoginCustomer();
    }
    if (email.contains('driver') || email.contains('tanmay')) {
      return await quickLoginDriver();
    }

    _currentUser = _currentUser.copyWith(email: email);
    _isLoggedIn = true;
    await _persistSession();
    return _currentUser;
  }

  Future<UserModel> quickLoginCustomer() async {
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
    try {
      if (auth != null) {
        final credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = credential.user;
        if (user != null) {
          final newUser = UserModel(
            uid: user.uid,
            fullName: fullName,
            email: email,
            phone: phone,
            userRole: userRole,
            carModel: carModel,
            carPlate: carPlate,
            createdAt: DateTime.now(),
          );
          if (db != null) {
            await db.collection('users').doc(newUser.uid).set(newUser.toMap());
          }
          _currentUser = newUser;
          _isLoggedIn = true;
          await _persistSession();
          return _currentUser;
        }
      }
    } catch (_) {}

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
