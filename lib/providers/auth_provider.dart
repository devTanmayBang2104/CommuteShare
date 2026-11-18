import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService;
  bool _isLoading = false;
  String? _errorMessage;

  AuthProvider(this._authService);

  UserModel get currentUser => _authService.currentUser;
  bool get isLoggedIn => _authService.isLoggedIn;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<bool> signIn(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _authService.signInWithEmail(email, password);
      _isLoading = false;
      notifyListeners();
      return user != null;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> signInAsCustomer() async {
    await _authService.quickLoginCustomer();
    notifyListeners();
  }

  Future<void> signInAsDriver() async {
    await _authService.quickLoginDriver();
    notifyListeners();
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required String phone,
    String userRole = 'passenger',
    String? carModel,
    String? carPlate,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _authService.registerUser(
        fullName: fullName,
        email: email,
        password: password,
        phone: phone,
        userRole: userRole,
        carModel: carModel,
        carPlate: carPlate,
      );
      _isLoading = false;
      notifyListeners();
      return user != null;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> updateProfile({
    required String fullName,
    required String phone,
    required String userRole,
    String? carModel,
    String? carPlate,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _authService.updateProfile(
        fullName: fullName,
        phone: phone,
        userRole: userRole,
        carModel: carModel,
        carPlate: carPlate,
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> switchRole(String newRole) async {
    final u = currentUser;
    await updateProfile(
      fullName: u.fullName,
      phone: u.phone,
      userRole: newRole,
      carModel: u.carModel,
      carPlate: u.carPlate,
    );
  }

  Future<void> signOut() async {
    await _authService.signOut();
    notifyListeners();
  }
}
