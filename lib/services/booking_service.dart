import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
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
  final FirebaseAuth? firebaseAuth;
  final http.Client _httpClient;
  final bool _enableRemoteRest;
  final List<BookingModel> _localBookings = [];

  // Top System Design Components
  final CircuitBreaker firestoreCircuitBreaker = CircuitBreaker(
    name: 'FirestoreBookings',
    failureThreshold: 3,
    resetTimeout: const Duration(seconds: 10),
  );
  final OtpBruteForceGuard otpGuard = OtpBruteForceGuard();
  final IdempotencyManager idempotencyManager = IdempotencyManager();

  static const String _storageKey = 'cs_local_bookings';

  String get _baseUrl => FirebaseConfig.collectionUrl('bookings');
  String get _apiKey => FirebaseConfig.apiKey;

  BookingService({
    this.firestore,
    this.firebaseAuth,
    http.Client? httpClient,
    bool? enableRemoteRest,
  })  : _httpClient = httpClient ?? http.Client(),
        _enableRemoteRest =
            enableRemoteRest ?? (firebaseAuth != null || httpClient != null) {
    _loadBookingsFromStorage();
  }

  /// Hydrates persisted bookings from SharedPreferences on non-web platforms.
  Future<void> hydrateFromDisk() async {
    if (kIsWeb) {
      _loadBookingsFromStorage();
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        _mergeBookingsJson(raw);
      }
    } catch (e) {
      debugPrint('Error hydrating bookings on mobile: $e');
    }
  }

  void _mergeBookingsJson(String raw) {
    final List<dynamic> decoded = jsonDecode(raw);
    for (final item in decoded) {
      final b = BookingModel.fromMap(Map<String, dynamic>.from(item));
      _upsertLocalBooking(b, preserveLocalOtp: true);
    }
  }

  void _upsertLocalBooking(BookingModel incoming, {bool preserveLocalOtp = true}) {
    final idx = _localBookings.indexWhere((x) => x.bookingId == incoming.bookingId);
    if (idx == -1) {
      _localBookings.add(incoming);
    } else {
      final existing = _localBookings[idx];
      final resolvedOtp = preserveLocalOtp &&
              incoming.otp == '****' &&
              existing.otp != '****'
          ? existing.otp
          : incoming.otp;
      _localBookings[idx] = incoming.copyWith(otp: resolvedOtp);
    }
  }

  void _loadBookingsFromStorage() {
    if (!kIsWeb) return;
    try {
      final raw = PlatformStorage.getItem(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        _mergeBookingsJson(raw);
      }
    } catch (e) {
      debugPrint('Error loading bookings from storage: $e');
    }
  }

  void _persistBookingsToStorage() {
    try {
      final data = _localBookings.map((b) => b.toMap()).toList();
      final encoded = jsonEncode(data);
      if (kIsWeb) {
        PlatformStorage.setItem(_storageKey, encoded);
      } else {
        SharedPreferences.getInstance().then((prefs) {
          prefs.setString(_storageKey, encoded);
        }).catchError((_) {});
      }
    } catch (e) {
      debugPrint('Error saving bookings to storage: $e');
    }
  }

  List<BookingModel> get localBookings => List.unmodifiable(_localBookings);

  /// Real-time Firestore snapshot listener scoped by [userId] when [firestore]
  /// is initialized; otherwise returns a conservative fallback stream.
  Stream<List<BookingModel>> watchBookingsForUser(String userId) {
    final db = firestore;
    if (db != null && userId.isNotEmpty) {
      return db
          .collection('bookings')
          .where('passengerId', isEqualTo: userId)
          .snapshots()
          .map((snapshot) {
        for (final d in snapshot.docs) {
          _upsertLocalBooking(BookingModel.fromMap(d.data(), docId: d.id));
        }
        _persistBookingsToStorage();
        return _localBookings
            .where((b) => b.passengerId == userId)
            .toList()
          ..sort((a, b) => b.bookedAt.compareTo(a.bookedAt));
      });
    }
    if (!_enableRemoteRest) {
      return Stream.value(_localBookings.where((b) => b.passengerId == userId).toList());
    }
    return Stream.periodic(const Duration(seconds: 15))
        .asyncMap((_) => getUserBookings(userId));
  }

  Stream<List<BookingModel>> get bookingsStream {
    final uid = firebaseAuth?.currentUser?.uid ?? '';
    final db = firestore;
    if (db != null && uid.isNotEmpty) {
      return watchBookingsForUser(uid);
    }
    if (!_enableRemoteRest) {
      return Stream.value(List<BookingModel>.from(_localBookings));
    }
    return Stream.periodic(const Duration(seconds: 15))
        .asyncMap((_) => uid.isNotEmpty ? getUserBookings(uid) : getAllBookings());
  }

  Future<List<BookingModel>> _runScopedRestQuery({
    required String fieldPath,
    required String value,
    bool redactOtp = false,
  }) async {
    final headers = await FirebaseConfig.authHeaders(firebaseAuth);
    final queryBody = {
      'structuredQuery': {
        'from': [
          {'collectionId': 'bookings'}
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': fieldPath},
            'op': 'EQUAL',
            'value': {'stringValue': value},
          }
        }
      }
    };
    final resp = await _httpClient.post(
      Uri.parse('${FirebaseConfig.queryUrl()}?key=$_apiKey'),
      headers: headers,
      body: jsonEncode(queryBody),
    );
    if (resp.statusCode >= 400) {
      throw FirestoreHttpException(
        statusCode: resp.statusCode,
        body: resp.body,
        operation: 'runScopedRestQuery($fieldPath)',
      );
    }
    final decoded = jsonDecode(resp.body) as List<dynamic>;
    final fetched = <BookingModel>[];
    for (final row in decoded) {
      final doc = (row as Map<String, dynamic>)['document'] as Map<String, dynamic>?;
      if (doc != null) {
        final b = _firestoreDocToBooking(doc, redactOtp: redactOtp);
        if (b != null) {
          _upsertLocalBooking(b, preserveLocalOtp: !redactOtp);
          fetched.add(b);
        }
      }
    }
    _persistBookingsToStorage();
    return fetched;
  }

  /// Get local + live bookings (scoped by authenticated UID when available).
  Future<List<BookingModel>> getAllBookings() async {
    _loadBookingsFromStorage();

    final uid = firebaseAuth?.currentUser?.uid;
    final db = firestore;
    if (db != null && uid != null && uid.isNotEmpty) {
      try {
        final snapshot = await db
            .collection('bookings')
            .where('passengerId', isEqualTo: uid)
            .get();
        for (final d in snapshot.docs) {
          _upsertLocalBooking(BookingModel.fromMap(d.data(), docId: d.id));
        }
        _persistBookingsToStorage();
      } catch (e) {
        debugPrint('Scoped getAllBookings SDK error: $e');
      }
    } else if (_enableRemoteRest && uid != null && uid.isNotEmpty) {
      try {
        await _runScopedRestQuery(fieldPath: 'passengerId', value: uid);
      } catch (e) {
        debugPrint('Scoped getAllBookings REST error: $e');
      }
    }

    _localBookings.sort((a, b) => b.bookedAt.compareTo(a.bookedAt));
    return List<BookingModel>.from(_localBookings);
  }

  bool get usesServerAtomicBooking => _enableRemoteRest || firestore != null;

  Future<BookingModel> _callCreateBookingAtomic(BookingModel draft) async {
    final url = '${FirebaseConfig.cloudFunctionUrl('createBookingAtomic')}?key=$_apiKey';
    final headers = await FirebaseConfig.authHeaders(firebaseAuth);
    final body = jsonEncode({
      'data': {
        'bookingId': draft.bookingId,
        'rideId': draft.rideId,
        'seatsBooked': draft.seatsBooked,
        'passengerName': draft.passengerName,
        'passengerPhone': draft.passengerPhone,
      }
    });
    final resp = await _httpClient.post(
      Uri.parse(url),
      headers: headers,
      body: body,
    );
    if (resp.statusCode >= 400) {
      throw FirestoreHttpException(
        statusCode: resp.statusCode,
        body: resp.body,
        operation: 'createBookingAtomic',
      );
    }
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final result = (decoded['result'] as Map<String, dynamic>?) ?? decoded;
    final serverBookingId = (result['bookingId'] as String?)?.isNotEmpty == true
        ? result['bookingId'] as String
        : draft.bookingId;
    final serverOtp = (result['otp'] as String?)?.isNotEmpty == true
        ? result['otp'] as String
        : draft.otp;
    final serverTotal = result['totalPrice'] is num
        ? (result['totalPrice'] as num).toDouble()
        : draft.totalPrice;
    final serverStatus = (result['status'] as String?)?.isNotEmpty == true
        ? result['status'] as String
        : draft.status;

    return draft.copyWith(
      bookingId: serverBookingId,
      otp: serverOtp,
      totalPrice: serverTotal,
      status: serverStatus,
    );
  }

  BookingModel? _firestoreDocToBooking(
    Map<String, dynamic> doc, {
    bool redactOtp = false,
  }) {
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
      final storedOtp = getString('otp');
      final storedHash = getString('otpHash');

      final model = BookingModel(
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
        otp: redactOtp
            ? '****'
            : (storedOtp.isNotEmpty
                ? storedOtp
                : (storedHash.isNotEmpty ? '****' : BookingModel.generateFallbackOtp(docId))),
        otpHash: storedHash.isNotEmpty ? storedHash : null,
      );
      return model;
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
    var effectiveBooking = booking;
    if (usesServerAtomicBooking) {
      try {
        effectiveBooking = await firestoreCircuitBreaker.execute(
          () => _callCreateBookingAtomic(booking),
        );
      } on FirestoreHttpException catch (e) {
        if (e.isClientError) rethrow; // Do NOT mask 4xx (403/400/409/412) as local success!
        await OfflineOutboxQueue().enqueue(
          type: 'create_booking',
          payload: booking.toMap(),
        );
      } catch (e) {
        debugPrint('Network/Circuit failure saving booking, queued in outbox: $e');
        await OfflineOutboxQueue().enqueue(
          type: 'create_booking',
          payload: booking.toMap(),
        );
      }
    }

    _upsertLocalBooking(effectiveBooking, preserveLocalOtp: true);
    _persistBookingsToStorage();
    return effectiveBooking;
  }

  /// Verifies booking OTP locally against its [otpHash] with brute-force lockout protection
  /// (used for offline / headless tests). Production clients should call [verifyBookingOtpRemote].
  bool verifyBookingOtp(BookingModel booking, String enteredOtp) {
    final trimmed = enteredOtp.trim();
    if (otpGuard.isLocked(booking.bookingId)) {
      final remaining = otpGuard.getRemainingLockoutSeconds(booking.bookingId);
      throw OtpLockedException(
        'Too many invalid OTP attempts. Verification locked for ${remaining}s.',
      );
    }

    if (trimmed.length != 4) {
      return false;
    }

    final isValid = booking.verifyOtp(trimmed);
    if (isValid) {
      otpGuard.recordSuccess(booking.bookingId);
      return true;
    } else {
      otpGuard.recordFailure(booking.bookingId);
      return false;
    }
  }

  /// Authoritative server-side OTP verification via Firebase Cloud Function (`verifyBoardingOtp`).
  /// Keeps both plaintext OTP and `otpHash` inaccessible to drivers on Firestore.
  /// Falls back to local [verifyBookingOtp] only when running offline without remote transport.
  Future<bool> verifyBookingOtpRemote(
    BookingModel booking,
    String enteredOtp,
  ) async {
    final trimmed = enteredOtp.trim();
    if (trimmed.length != 4) {
      return false;
    }

    if (!_enableRemoteRest && booking.otpHash.isNotEmpty) {
      return verifyBookingOtp(booking, trimmed);
    }

    if (_enableRemoteRest) {
      final url = FirebaseConfig.cloudFunctionUrl('verifyBoardingOtp');
      final headers = await FirebaseConfig.authHeaders(firebaseAuth);
      final resp = await _httpClient.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode({
          'data': {
            'bookingId': booking.bookingId,
            'otp': trimmed,
          }
        }),
      );

      if (resp.statusCode == 429) {
        throw OtpLockedException(
          'Too many invalid OTP attempts on server. Verification locked.',
        );
      }

      if (resp.statusCode >= 400) {
        final lower = resp.body.toLowerCase();
        if (lower.contains('resource-exhausted') || lower.contains('locked')) {
          throw OtpLockedException(
            'Maximum OTP attempts reached on server. Re-issue boarding PIN.',
          );
        }
        throw FirestoreHttpException(
          statusCode: resp.statusCode,
          body: resp.body,
          operation: 'verifyBoardingOtp',
        );
      }

      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final result = (decoded['result'] as Map<String, dynamic>?) ?? decoded;
      if (result['locked'] == true) {
        throw OtpLockedException(
          'Maximum OTP attempts reached on server. Verification locked.',
        );
      }
      final verified = result['verified'] == true;
      if (verified) {
        otpGuard.recordSuccess(booking.bookingId);
      }
      return verified;
    }

    return verifyBookingOtp(booking, trimmed);
  }

  /// Rotates/re-issues a fresh 4-digit boarding PIN for [bookingId] on behalf of
  /// [passengerId] and resets any OTP brute-force lockout.
  Future<String> reissueBoardingOtp(String bookingId, String passengerId) async {
    final idx = _localBookings.indexWhere((b) => b.bookingId == bookingId);
    if (idx != -1 && _localBookings[idx].passengerId != passengerId) {
      throw StateError('Only the booking passenger can re-issue the boarding PIN.');
    }

    late final String newOtp;
    if (usesServerAtomicBooking) {
      final url = '${FirebaseConfig.cloudFunctionUrl('reissueBoardingOtp')}?key=$_apiKey';
      final headers = await FirebaseConfig.authHeaders(firebaseAuth);
      final resp = await _httpClient.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode({
          'data': {'bookingId': bookingId}
        }),
      );
      if (resp.statusCode >= 400) {
        throw FirestoreHttpException(
          statusCode: resp.statusCode,
          body: resp.body,
          operation: 'reissueBoardingOtp',
        );
      }
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final result = (decoded['result'] as Map<String, dynamic>?) ?? decoded;
      final serverOtp = result['otp']?.toString() ?? '';
      newOtp = serverOtp.length == 4 ? serverOtp : OtpCrypto.generateSecureOtp();
    } else {
      newOtp = OtpCrypto.generateSecureOtp();
    }

    otpGuard.recordSuccess(bookingId);
    if (idx != -1) {
      _localBookings[idx] = _localBookings[idx].copyWith(otp: newOtp);
      _persistBookingsToStorage();
    }
    return newOtp;
  }

  /// Scoped passenger query (only fetches bookings belonging to [passengerId]).
  Future<List<BookingModel>> getUserBookings(String passengerId) async {
    _loadBookingsFromStorage();
    final db = firestore;
    if (db != null) {
      try {
        final snapshot = await db
            .collection('bookings')
            .where('passengerId', isEqualTo: passengerId)
            .get();
        for (final d in snapshot.docs) {
          _upsertLocalBooking(BookingModel.fromMap(d.data(), docId: d.id));
        }
        _persistBookingsToStorage();
      } catch (e) {
        debugPrint('Error querying passenger bookings: $e');
      }
    } else if (_enableRemoteRest) {
      try {
        await _runScopedRestQuery(
          fieldPath: 'passengerId',
          value: passengerId,
          redactOtp: false,
        );
      } catch (e) {
        debugPrint('REST scoped passenger query error: $e');
      }
    }

    return _localBookings
        .where((b) => b.passengerId == passengerId)
        .toList()
      ..sort((a, b) => b.bookedAt.compareTo(a.bookedAt));
  }

  Future<void> _callCancelBookingAtomic(String bookingId) async {
    final url = '${FirebaseConfig.cloudFunctionUrl('cancelBookingAtomic')}?key=$_apiKey';
    final headers = await FirebaseConfig.authHeaders(firebaseAuth);
    final resp = await _httpClient.post(
      Uri.parse(url),
      headers: headers,
      body: jsonEncode({
        'data': {'bookingId': bookingId}
      }),
    );
    if (resp.statusCode >= 400) {
      throw FirestoreHttpException(
        statusCode: resp.statusCode,
        body: resp.body,
        operation: 'cancelBookingAtomic',
      );
    }
  }

  /// Cancels a booking atomically via `cancelBookingAtomic` Cloud Function so
  /// reserved seats are restored to the parent ride in the same transaction.
  Future<bool> cancelBooking(String bookingId) async {
    if (usesServerAtomicBooking) {
      try {
        await firestoreCircuitBreaker.execute(
          () => _callCancelBookingAtomic(bookingId),
        );
      } on FirestoreHttpException catch (e) {
        if (e.isClientError) rethrow;
        await OfflineOutboxQueue().enqueue(
          type: 'cancel_booking',
          payload: {'bookingId': bookingId, 'status': 'cancelled'},
        );
      } catch (_) {
        await OfflineOutboxQueue().enqueue(
          type: 'cancel_booking',
          payload: {'bookingId': bookingId, 'status': 'cancelled'},
        );
      }
    }

    final index = _localBookings.indexWhere((b) => b.bookingId == bookingId);
    if (index != -1) {
      _localBookings[index] = _localBookings[index].copyWith(status: 'cancelled');
      _persistBookingsToStorage();
      return true;
    }
    return false;
  }

  Future<bool> updateBookingStatus(String bookingId, String newStatus) async {
    final db = firestore;
    if (db != null) {
      await db.collection('bookings').doc(bookingId).update({'status': newStatus});
    } else if (_enableRemoteRest) {
      try {
        final url = '$_baseUrl/$bookingId?updateMask.fieldPaths=status&key=$_apiKey';
        final headers = await FirebaseConfig.authHeaders(firebaseAuth);
        final updateDoc = {
          'fields': {
            'status': {'stringValue': newStatus}
          }
        };
        final resp = await _httpClient.patch(
          Uri.parse(url),
          headers: headers,
          body: jsonEncode(updateDoc),
        );
        if (resp.statusCode >= 400 && resp.statusCode < 500) {
          throw FirestoreHttpException(
            statusCode: resp.statusCode,
            body: resp.body,
            operation: 'updateBookingStatus',
          );
        }
        if (resp.statusCode >= 500) {
          throw FirestoreHttpException(
            statusCode: resp.statusCode,
            body: resp.body,
            operation: 'updateBookingStatus',
          );
        }
      } on FirestoreHttpException catch (e) {
        if (e.isClientError) rethrow;
        await OfflineOutboxQueue().enqueue(
          type: 'update_booking_status',
          payload: {'bookingId': bookingId, 'status': newStatus},
        );
      } catch (_) {
        await OfflineOutboxQueue().enqueue(
          type: 'update_booking_status',
          payload: {'bookingId': bookingId, 'status': newStatus},
        );
      }
    }

    final index = _localBookings.indexWhere((b) => b.bookingId == bookingId);
    if (index != -1) {
      _localBookings[index] = _localBookings[index].copyWith(status: newStatus);
      _persistBookingsToStorage();
      return true;
    }
    return false;
  }

  Future<void> completeRideBookings(String rideId) async {
    final bookings = await getBookingsForRide(rideId);
    for (final b in bookings) {
      if (b.status != 'cancelled') {
        await updateBookingStatus(b.bookingId, 'completed');
      }
    }
  }

  /// Scoped query for bookings on [rideId] (redacts plaintext OTP for driver safety).
  Future<List<BookingModel>> getBookingsForRide(String rideId) async {
    _loadBookingsFromStorage();
    final db = firestore;
    if (db != null) {
      try {
        final snapshot = await db
            .collection('bookings')
            .where('rideId', isEqualTo: rideId)
            .get();
        for (final d in snapshot.docs) {
          _upsertLocalBooking(
            BookingModel.fromMap(d.data(), docId: d.id).redactedForDriver(),
            preserveLocalOtp: true,
          );
        }
        _persistBookingsToStorage();
      } catch (e) {
        debugPrint('Error loading ride bookings: $e');
      }
    } else if (_enableRemoteRest) {
      try {
        await _runScopedRestQuery(
          fieldPath: 'rideId',
          value: rideId,
          redactOtp: true,
        );
      } catch (e) {
        debugPrint('REST ride bookings query error: $e');
      }
    }

    return _localBookings
        .where((b) => b.rideId == rideId && b.status != 'cancelled')
        .toList();
  }

  /// Scoped query for all bookings belonging to [driverId] (plaintext OTP redacted).
  Future<List<BookingModel>> getBookingsForDriver(String driverId) async {
    _loadBookingsFromStorage();
    final db = firestore;
    if (db != null) {
      try {
        final snapshot = await db
            .collection('bookings')
            .where('driverId', isEqualTo: driverId)
            .get();
        for (final d in snapshot.docs) {
          _upsertLocalBooking(
            BookingModel.fromMap(d.data(), docId: d.id).redactedForDriver(),
            preserveLocalOtp: true,
          );
        }
        _persistBookingsToStorage();
      } catch (e) {
        debugPrint('Error loading driver bookings: $e');
      }
    } else if (_enableRemoteRest) {
      try {
        await _runScopedRestQuery(
          fieldPath: 'driverId',
          value: driverId,
          redactOtp: true,
        );
      } catch (e) {
        debugPrint('REST driver bookings query error: $e');
      }
    }

    return _localBookings
        .where((b) => b.driverId == driverId && b.status != 'cancelled')
        .toList();
  }

  /// Rate a booking (passenger rates the trip)
  Future<bool> rateBooking(String bookingId, double rating, [String? driverId]) async {
    if (firestore != null) {
      await firestore!.collection('bookings').doc(bookingId).update({
        'rating': rating,
        'status': 'completed',
      });
    } else if (_enableRemoteRest) {
      final url =
          '$_baseUrl/$bookingId?updateMask.fieldPaths=rating&updateMask.fieldPaths=status&key=$_apiKey';
      final headers = await FirebaseConfig.authHeaders(firebaseAuth);
      final updateDoc = {
        'fields': {
          'rating': {'doubleValue': rating},
          'status': {'stringValue': 'completed'},
        }
      };
      final resp = await _httpClient.patch(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(updateDoc),
      );
      if (resp.statusCode >= 400) {
        throw FirestoreHttpException(
          statusCode: resp.statusCode,
          body: resp.body,
          operation: 'rateBooking',
        );
      }
    }

    if (driverId != null && driverId.isNotEmpty) {
      final driverBookings = await getBookingsForDriver(driverId);
      final ratings = driverBookings
          .where((b) => b.rating != null)
          .map((b) => b.rating!)
          .toList();
      if (!ratings.contains(rating)) ratings.add(rating);
      final avg = ratings.isEmpty
          ? rating
          : (ratings.reduce((a, b) => a + b) / ratings.length);
      await updateDriverRating(driverId, avg, driverBookings.length);
    }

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

  /// Update driver's average rating in Firestore users collection
  Future<void> updateDriverRating(
    String driverUid,
    double newAvgRating,
    int totalRides,
  ) async {
    try {
      final usersBaseUrl = FirebaseConfig.collectionUrl('users');
      final url =
          '$usersBaseUrl/$driverUid?updateMask.fieldPaths=rating&updateMask.fieldPaths=totalRides&key=$_apiKey';
      final headers = await FirebaseConfig.authHeaders(firebaseAuth);
      final updateDoc = {
        'fields': {
          'rating': {'doubleValue': newAvgRating},
          'totalRides': {'integerValue': totalRides.toString()},
        }
      };
      await _httpClient.patch(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(updateDoc),
      );
    } catch (e) {
      debugPrint('Error updating driver rating: $e');
    }
  }

  /// Replays a single booking mutation from [OfflineOutboxQueue].
  Future<bool> replayMutation(OutboxMutation mutation) async {
    try {
      switch (mutation.type) {
        case 'create_booking':
          final booking = BookingModel.fromMap(mutation.payload);
          if (!usesServerAtomicBooking) return true;
          final confirmed = await _callCreateBookingAtomic(booking);
          _upsertLocalBooking(confirmed, preserveLocalOtp: true);
          _persistBookingsToStorage();
          return true;
        case 'cancel_booking':
          final cancelId = mutation.payload['bookingId'] as String?;
          if (cancelId == null) return false;
          if (!usesServerAtomicBooking) return true;
          await _callCancelBookingAtomic(cancelId);
          return true;
        case 'update_booking_status':
          final bookingId = mutation.payload['bookingId'] as String?;
          final status = mutation.payload['status'] as String? ??
              (mutation.type == 'cancel_booking' ? 'cancelled' : null);
          if (bookingId == null || status == null) return false;
          if (firestore != null) {
            await firestore!
                .collection('bookings')
                .doc(bookingId)
                .update({'status': status});
            return true;
          }
          if (!_enableRemoteRest) return true;
          final headers = await FirebaseConfig.authHeaders(firebaseAuth);
          final resp = await _httpClient.patch(
            Uri.parse('$_baseUrl/$bookingId?updateMask.fieldPaths=status&key=$_apiKey'),
            headers: headers,
            body: jsonEncode({
              'fields': {
                'status': {'stringValue': status}
              }
            }),
          );
          return resp.statusCode >= 200 && resp.statusCode < 300;
        default:
          return false;
      }
    } catch (_) {
      return false;
    }
  }
}
