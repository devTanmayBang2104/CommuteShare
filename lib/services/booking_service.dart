import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import '../utils/platform_storage.dart';
import '../models/booking_model.dart';
import '../core/system_design.dart';

class OtpLockedException implements Exception {
  final String message;
  OtpLockedException(this.message);

  @override
  String toString() => message;
}

class BookingService {
  final FirebaseFirestore? firestore;
  final List<BookingModel> _localBookings = [];

  // Top System Design Components
  final CircuitBreaker firestoreCircuitBreaker = CircuitBreaker(
    name: 'FirestoreBookings',
    failureThreshold: 3,
    resetTimeout: const Duration(seconds: 10),
  );
  final OtpBruteForceGuard otpGuard = OtpBruteForceGuard();
  final IdempotencyManager idempotencyManager = IdempotencyManager();

  static const String _projectId = 'commuteshare-f5297';
  static const String _apiKey = 'AIzaSyBqebWLFmez9WAew2CMJlT3Bgnbvx2liMk';
  static const String _baseUrl =
      'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings';

  BookingService({this.firestore}) {
    _loadBookingsFromStorage();
  }

  void _loadBookingsFromStorage() {
    if (kIsWeb) {
      try {
        final raw = PlatformStorage.getItem('cs_local_bookings');
        if (raw != null && raw.isNotEmpty) {
          final List<dynamic> decoded = jsonDecode(raw);
          for (final item in decoded) {
            final b = BookingModel.fromMap(Map<String, dynamic>.from(item));
            final idx = _localBookings.indexWhere((x) => x.bookingId == b.bookingId);
            if (idx == -1) {
              _localBookings.add(b);
            } else {
              _localBookings[idx] = b;
            }
          }
        }
      } catch (e) {
        debugPrint('Error loading bookings from storage: $e');
      }
    }
  }

  void _persistBookingsToStorage() {
    if (kIsWeb) {
      try {
        final data = _localBookings.map((b) => b.toMap()).toList();
        PlatformStorage.setItem('cs_local_bookings', jsonEncode(data));
      } catch (e) {
        debugPrint('Error saving bookings to storage: $e');
      }
    }
  }

  List<BookingModel> get localBookings => List.unmodifiable(_localBookings);

  Stream<List<BookingModel>> get bookingsStream {
    return Stream.periodic(const Duration(seconds: 3))
        .asyncMap((_) => getAllBookings());
  }

  /// Get ALL bookings merging live Firestore REST + local storage.
  /// Driver manifests and passenger trips use this to update in real time.
  Future<List<BookingModel>> getAllBookings() async {
    _loadBookingsFromStorage();

    // 1. Fetch live from Cloud Firestore REST
    try {
      final resp = await http.get(Uri.parse('$_baseUrl?key=$_apiKey'));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final docs = data['documents'] as List<dynamic>? ?? [];
        for (final d in docs) {
          final b = _firestoreDocToBooking(d as Map<String, dynamic>);
          if (b != null) {
            final idx = _localBookings.indexWhere((x) => x.bookingId == b.bookingId);
            if (idx == -1) {
              _localBookings.add(b);
            } else {
              _localBookings[idx] = b;
            }
          }
        }
        _persistBookingsToStorage();
      }
    } catch (e) {
      debugPrint('Error in getAllBookings: $e');
    }

    // 2. Firestore SDK fallback
    final db = firestore;
    if (db != null) {
      try {
        final snapshot = await db.collection('bookings').get();
        if (snapshot.docs.isNotEmpty) {
          for (final d in snapshot.docs) {
            final b = BookingModel.fromMap(d.data(), docId: d.id);
            final idx = _localBookings.indexWhere((x) => x.bookingId == b.bookingId);
            if (idx == -1) {
              _localBookings.add(b);
            } else {
              _localBookings[idx] = b;
            }
          }
          _persistBookingsToStorage();
        }
      } catch (_) {}
    }

    _localBookings.sort((a, b) => b.bookedAt.compareTo(a.bookedAt));
    return List<BookingModel>.from(_localBookings);
  }

  Map<String, dynamic> _bookingToFirestoreRest(BookingModel b) {
    final fields = <String, dynamic>{
      'bookingId': {'stringValue': b.bookingId},
      'rideId': {'stringValue': b.rideId},
      'driverId': {'stringValue': b.driverId},
      'passengerId': {'stringValue': b.passengerId},
      'passengerName': {'stringValue': b.passengerName},
      'passengerPhone': {'stringValue': b.passengerPhone},
      'driverName': {'stringValue': b.driverName},
      'originCity': {'stringValue': b.originCity},
      'destinationCity': {'stringValue': b.destinationCity},
      'departureTime': {'stringValue': b.departureTime.toIso8601String()},
      'seatsBooked': {'integerValue': b.seatsBooked.toString()},
      'totalPrice': {'doubleValue': b.totalPrice},
      'status': {'stringValue': b.status},
      'bookedAt': {'stringValue': b.bookedAt.toIso8601String()},
      'otp': {'stringValue': b.otp},
    };
    if (b.rating != null) {
      fields['rating'] = {'doubleValue': b.rating};
    }
    return {'fields': fields};
  }

  BookingModel? _firestoreDocToBooking(Map<String, dynamic> doc) {
    try {
      final fields = doc['fields'] as Map<String, dynamic>? ?? {};
      String getString(String key, [String def = '']) =>
          (fields[key]?['stringValue'] as String?) ?? def;
      int getInt(String key, [int def = 1]) {
        final val = fields[key]?['integerValue'];
        if (val is String) return int.tryParse(val) ?? def;
        if (val is int) return val;
        return def;
      }

      double getDouble(String key, [double def = 0.0]) {
        final d = fields[key]?['doubleValue'];
        if (d is num) return d.toDouble();
        final i = fields[key]?['integerValue'];
        if (i is String) return double.tryParse(i) ?? def;
        return def;
      }

      final docPath = doc['name'] as String? ?? '';
      final docId = docPath.split('/').last;

      return BookingModel(
        bookingId: getString('bookingId', docId),
        rideId: getString('rideId'),
        driverId: getString('driverId'),
        passengerId: getString('passengerId'),
        passengerName: getString('passengerName'),
        passengerPhone: getString('passengerPhone'),
        driverName: getString('driverName'),
        originCity: getString('originCity'),
        destinationCity: getString('destinationCity'),
        departureTime:
            DateTime.tryParse(getString('departureTime')) ?? DateTime.now(),
        seatsBooked: getInt('seatsBooked', 1),
        totalPrice: getDouble('totalPrice', 0.0),
        status: getString('status', 'confirmed'),
        bookedAt:
            DateTime.tryParse(getString('bookedAt')) ?? DateTime.now(),
        rating: fields.containsKey('rating') ? getDouble('rating', 0.0) : null,
        otp: getString('otp', BookingModel.generateFallbackOtp(docId)),
      );
    } catch (e) {
      debugPrint('Error parsing firestore booking doc: $e');
      return null;
    }
  }

  Future<BookingModel> createBooking(
    BookingModel booking, {
    String? idempotencyKey,
  }) async {
    if (idempotencyKey != null && idempotencyKey.isNotEmpty) {
      return idempotencyManager.execute(
        idempotencyKey: idempotencyKey,
        operation: () => _createBookingInternal(booking),
      );
    }
    return _createBookingInternal(booking);
  }

  Future<BookingModel> _createBookingInternal(BookingModel booking) async {
    // 1. Post to Cloud Firestore REST protected by Circuit Breaker
    try {
      await firestoreCircuitBreaker.execute(() async {
        final url = '$_baseUrl/${booking.bookingId}?key=$_apiKey';
        final body = jsonEncode(_bookingToFirestoreRest(booking));
        final resp = await http.patch(
          Uri.parse(url),
          headers: {'Content-Type': 'application/json'},
          body: body,
        );
        if (resp.statusCode >= 500) {
          throw Exception('Firestore 5xx Server Error: ${resp.statusCode}');
        }
      });
      debugPrint('Created booking in Cloud Firestore: ${booking.bookingId}');
    } catch (e) {
      debugPrint('Error saving booking to Cloud Firestore: $e');
      // Offline outbox queue fallback for guaranteed eventual consistency
      OfflineOutboxQueue().enqueue(
        type: 'create_booking',
        payload: booking.toMap(),
      );
    }

    // 2. Firestore SDK fallback
    final db = firestore;
    if (db != null) {
      try {
        await db.collection('bookings').doc(booking.bookingId).set(booking.toMap());
      } catch (_) {}
    }

    final idx = _localBookings.indexWhere((x) => x.bookingId == booking.bookingId);
    if (idx == -1) {
      _localBookings.insert(0, booking);
    } else {
      _localBookings[idx] = booking;
    }
    _persistBookingsToStorage();
    return booking;
  }

  /// Verifies booking OTP with Brute-Force Rate Limiting Guard
  bool verifyBookingOtp(BookingModel booking, String enteredOtp) {
    if (otpGuard.isLocked(booking.bookingId)) {
      final remaining = otpGuard.getRemainingLockoutSeconds(booking.bookingId);
      throw OtpLockedException(
        'Too many invalid OTP attempts. Verification locked for ${remaining}s.',
      );
    }

    final isValid = booking.verifyOtp(enteredOtp);
    if (isValid) {
      otpGuard.recordSuccess(booking.bookingId);
      return true;
    } else {
      otpGuard.recordFailure(booking.bookingId);
      return false;
    }
  }

  Future<List<BookingModel>> getUserBookings(String passengerId) async {
    final all = await getAllBookings();
    return all.where((b) => b.passengerId == passengerId).toList();
  }

  Future<bool> cancelBooking(String bookingId) async {
    try {
      final url = '$_baseUrl/$bookingId?updateMask.fieldPaths=status&key=$_apiKey';
      final updateDoc = {
        'fields': {
          'status': {'stringValue': 'cancelled'}
        }
      };
      await http.patch(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(updateDoc),
      );
    } catch (_) {}

    final index = _localBookings.indexWhere((b) => b.bookingId == bookingId);
    if (index != -1) {
      _localBookings[index] = _localBookings[index].copyWith(status: 'cancelled');
      _persistBookingsToStorage();
      return true;
    }
    return false;
  }

  Future<bool> updateBookingStatus(String bookingId, String newStatus) async {
    try {
      final url = '$_baseUrl/$bookingId?updateMask.fieldPaths=status&key=$_apiKey';
      final updateDoc = {
        'fields': {
          'status': {'stringValue': newStatus}
        }
      };
      await http.patch(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(updateDoc),
      );
    } catch (e) {
      debugPrint('Error updating booking status in Cloud Firestore: $e');
    }

    final index = _localBookings.indexWhere((b) => b.bookingId == bookingId);
    if (index != -1) {
      _localBookings[index] = _localBookings[index].copyWith(status: newStatus);
      _persistBookingsToStorage();
      return true;
    }
    return true;
  }

  Future<void> completeRideBookings(String rideId) async {
    final bookings = await getBookingsForRide(rideId);
    for (final b in bookings) {
      if (b.status != 'cancelled') {
        await updateBookingStatus(b.bookingId, 'completed');
      }
    }
  }

  /// Get all bookings for a specific ride (used by driver to see who booked)
  Future<List<BookingModel>> getBookingsForRide(String rideId) async {
    final all = await getAllBookings();
    return all.where((b) => b.rideId == rideId && b.status != 'cancelled').toList();
  }

  /// Get all bookings for a specific driver
  Future<List<BookingModel>> getBookingsForDriver(String driverId) async {
    final all = await getAllBookings();
    return all.where((b) => b.driverId == driverId && b.status != 'cancelled').toList();
  }

  /// Rate a booking (passenger rates the trip)
  Future<bool> rateBooking(String bookingId, double rating, [String? driverId]) async {
    try {
      final url = '$_baseUrl/$bookingId?updateMask.fieldPaths=rating&updateMask.fieldPaths=status&key=$_apiKey';
      final updateDoc = {
        'fields': {
          'rating': {'doubleValue': rating},
          'status': {'stringValue': 'completed'},
        }
      };
      final resp = await http.patch(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(updateDoc),
      );
      debugPrint('Rate booking response: ${resp.statusCode}');

      if (driverId != null && driverId.isNotEmpty) {
        final driverBookings = await getBookingsForDriver(driverId);
        final ratings = driverBookings
            .where((b) => b.rating != null)
            .map((b) => b.rating!)
            .toList();
        if (!ratings.contains(rating)) ratings.add(rating);
        final avg = ratings.isEmpty ? rating : (ratings.reduce((a, b) => a + b) / ratings.length);
        await updateDriverRating(driverId, avg, driverBookings.length);
      }

      final idx = _localBookings.indexWhere((b) => b.bookingId == bookingId);
      if (idx != -1) {
        _localBookings[idx] = _localBookings[idx].copyWith(
          rating: rating,
          status: 'completed',
        );
        _persistBookingsToStorage();
      }

      return resp.statusCode == 200 || idx != -1;
    } catch (e) {
      debugPrint('Error rating booking: $e');
      final idx = _localBookings.indexWhere((b) => b.bookingId == bookingId);
      if (idx != -1) {
        _localBookings[idx] = _localBookings[idx].copyWith(
          rating: rating,
          status: 'completed',
        );
        _persistBookingsToStorage();
        return true;
      }
      return false;
    }
  }

  /// Update driver's average rating in Firestore users collection
  Future<void> updateDriverRating(String driverUid, double newAvgRating, int totalRides) async {
    try {
      const usersBaseUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users';
      final url = '$usersBaseUrl/$driverUid?updateMask.fieldPaths=rating&updateMask.fieldPaths=totalRides&key=$_apiKey';
      final updateDoc = {
        'fields': {
          'rating': {'doubleValue': newAvgRating},
          'totalRides': {'integerValue': totalRides.toString()},
        }
      };
      await http.patch(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(updateDoc),
      );
      debugPrint('Updated driver $driverUid rating to $newAvgRating');
    } catch (e) {
      debugPrint('Error updating driver rating: $e');
    }
  }
}
