import 'package:flutter/material.dart';
import '../models/booking_model.dart';
import '../services/booking_service.dart';

class BookingProvider with ChangeNotifier {
  final BookingService _bookingService;
  List<BookingModel> _allBookings = [];
  List<BookingModel> _userBookings = [];
  List<BookingModel> _driverBookings = [];
  final Map<String, List<BookingModel>> _rideBookings = {}; // rideId -> bookings
  bool _isLoading = false;
  String? _currentUserId;
  String? _currentDriverId;

  BookingProvider(this._bookingService) {
    _initStream();
  }

  void _initStream() {
    try {
      _bookingService.bookingsStream.listen((updatedBookings) {
        if (updatedBookings.isNotEmpty) {
          _allBookings = List.from(updatedBookings);
          _rebuildCaches();
          notifyListeners();
        }
      });
    } catch (_) {}
  }

  void _rebuildCaches() {
    _rideBookings.clear();
    for (final b in _allBookings) {
      if (b.status != 'cancelled') {
        _rideBookings.putIfAbsent(b.rideId, () => []).add(b);
      }
    }

    if (_currentUserId != null && _currentUserId!.isNotEmpty) {
      _userBookings = _allBookings.where((b) => b.passengerId == _currentUserId).toList();
    }
    if (_currentDriverId != null && _currentDriverId!.isNotEmpty) {
      _driverBookings = _allBookings.where((b) => b.driverId == _currentDriverId && b.status != 'cancelled').toList();
    }
  }

  List<BookingModel> get userBookings => _userBookings;
  List<BookingModel> get driverBookings => _driverBookings;
  bool get isLoading => _isLoading;
  bool get usesServerAtomicBooking => _bookingService.usesServerAtomicBooking;

  /// Get cached bookings for a specific ride
  List<BookingModel> getBookingsForRide(String rideId) => _rideBookings[rideId] ?? [];

  Future<void> loadUserBookings(String userId) async {
    _currentUserId = userId;
    _isLoading = true;
    notifyListeners();
    try {
      _userBookings = await _bookingService.getUserBookings(userId);
      _rebuildCaches();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Creates a booking atomically (via `createBookingAtomic` Cloud Function when online)
  /// and returns the confirmed [BookingModel] including server-issued OTP & exact fare.
  Future<BookingModel?> createBookingAtomic(
    BookingModel booking, {
    String? idempotencyKey,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final created = await _bookingService.createBooking(
        booking,
        idempotencyKey: idempotencyKey,
      );
      _allBookings.removeWhere((b) => b.bookingId == created.bookingId);
      _allBookings.insert(0, created);
      _userBookings.removeWhere((b) => b.bookingId == created.bookingId);
      _userBookings.insert(0, created);
      _rebuildCaches();
      _isLoading = false;
      notifyListeners();
      return created;
    } catch (_) {
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  Future<bool> createBooking(BookingModel booking, {String? idempotencyKey}) async {
    return (await createBookingAtomic(booking, idempotencyKey: idempotencyKey)) != null;
  }

  /// Re-issues a fresh 4-digit boarding PIN for a passenger and clears any lockout.
  Future<String?> reissueBoardingOtp(String bookingId, String passengerId) async {
    try {
      final newOtp = await _bookingService.reissueBoardingOtp(bookingId, passengerId);
      for (final list in [_allBookings, _userBookings]) {
        final idx = list.indexWhere((b) => b.bookingId == bookingId);
        if (idx != -1) {
          list[idx] = list[idx].copyWith(otp: newOtp);
        }
      }
      _rebuildCaches();
      notifyListeners();
      return newOtp;
    } catch (_) {
      return null;
    }
  }

  Future<bool> cancelBooking(String bookingId) async {
    final success = await _bookingService.cancelBooking(bookingId);
    if (success) {
      final idx = _userBookings.indexWhere((b) => b.bookingId == bookingId);
      if (idx != -1) {
        _userBookings[idx] = _userBookings[idx].copyWith(status: 'cancelled');
        notifyListeners();
      }
    }
    return success;
  }

  /// Verify passenger's OTP against its SHA-256 hash and brute-force guard,
  /// then mark booking as `in_progress` (onboard).
  Future<bool> verifyOtp(String bookingId, String enteredOtp) async {
    BookingModel? target;
    for (final b in _userBookings) {
      if (b.bookingId == bookingId) {
        target = b;
        break;
      }
    }
    if (target == null) {
      for (final b in _driverBookings) {
        if (b.bookingId == bookingId) {
          target = b;
          break;
        }
      }
    }
    if (target == null) {
      for (final list in _rideBookings.values) {
        for (final b in list) {
          if (b.bookingId == bookingId) {
            target = b;
            break;
          }
        }
        if (target != null) break;
      }
    }

    if (target != null &&
        await _bookingService.verifyBookingOtpRemote(target, enteredOtp)) {
      await _bookingService.updateBookingStatus(bookingId, 'in_progress');
      _updateLocalBookingStatus(bookingId, 'in_progress');
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Mark booking as completed (upon arrival at destination)
  Future<bool> completeBooking(String bookingId) async {
    final success = await _bookingService.updateBookingStatus(bookingId, 'completed');
    if (success) {
      _updateLocalBookingStatus(bookingId, 'completed');
      notifyListeners();
    }
    return success;
  }

  /// Mark all bookings of a ride as completed (when driver completes trip)
  Future<void> completeRideAndBookings(String rideId) async {
    await _bookingService.completeRideBookings(rideId);
    final list = _rideBookings[rideId];
    if (list != null) {
      for (int i = 0; i < list.length; i++) {
        if (list[i].status != 'cancelled') {
          list[i] = list[i].copyWith(status: 'completed');
        }
      }
    }
    for (int i = 0; i < _userBookings.length; i++) {
      if (_userBookings[i].rideId == rideId && _userBookings[i].status != 'cancelled') {
        _userBookings[i] = _userBookings[i].copyWith(status: 'completed');
      }
    }
    notifyListeners();
  }

  void _updateLocalBookingStatus(String bookingId, String status) {
    final uIdx = _userBookings.indexWhere((b) => b.bookingId == bookingId);
    if (uIdx != -1) {
      _userBookings[uIdx] = _userBookings[uIdx].copyWith(status: status);
    }
    for (final list in _rideBookings.values) {
      final rIdx = list.indexWhere((b) => b.bookingId == bookingId);
      if (rIdx != -1) {
        list[rIdx] = list[rIdx].copyWith(status: status);
      }
    }
  }

  /// Load bookings for a ride (driver wants to see who booked)
  Future<List<BookingModel>> loadBookingsForRide(String rideId) async {
    try {
      final bookings = await _bookingService.getBookingsForRide(rideId);
      _rideBookings[rideId] = bookings;
      notifyListeners();
      return bookings;
    } catch (e) {
      debugPrint('Error loading bookings for ride: $e');
      return [];
    }
  }

  /// Load all bookings for a driver
  Future<List<BookingModel>> loadDriverBookings(String driverId) async {
    _currentDriverId = driverId;
    try {
      _driverBookings = await _bookingService.getBookingsForDriver(driverId);
      _rebuildCaches();
      notifyListeners();
      return _driverBookings;
    } catch (_) {
      return [];
    }
  }

  /// Rate a booking and update driver rating
  Future<bool> rateBooking(String bookingId, double rating, String driverUid) async {
    final success = await _bookingService.rateBooking(bookingId, rating, driverUid);
    if (success) {
      // Update local state
      final idx = _userBookings.indexWhere((b) => b.bookingId == bookingId);
      if (idx != -1) {
        _userBookings[idx] = _userBookings[idx].copyWith(rating: rating, status: 'completed');
      }
      notifyListeners();
    }
    return success;
  }
}
