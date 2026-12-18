import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/platform_storage.dart';
import '../models/ride_model.dart';
import '../core/system_design.dart';
import 'mock_data.dart';

class RideService {
  final FirebaseFirestore? firestore;
  final FirebaseAuth? firebaseAuth;
  final http.Client _httpClient;
  final bool _enableRemoteRest;
  final List<RideModel> _localRides = [];
  final Map<String, Future<void>> _seatLocks = {};

  // Top System Design Components
  final CircuitBreaker firestoreCircuitBreaker = CircuitBreaker(
    name: 'FirestoreRides',
    failureThreshold: 3,
    resetTimeout: const Duration(seconds: 10),
  );
  final TokenBucketRateLimiter searchRateLimiter = TokenBucketRateLimiter(
    capacity: 15,
    refillRatePerSecond: 3,
  );
  final TieredCacheManager<List<RideModel>> searchCache = TieredCacheManager(
    namespace: 'ride_searches',
    maxL1Entries: 50,
    defaultTtl: const Duration(minutes: 3),
  );

  static const String _storageKey = 'cs_custom_rides';

  String get _baseUrl => FirebaseConfig.collectionUrl('rides');
  String get _apiKey => FirebaseConfig.apiKey;

  RideService({
    this.firestore,
    this.firebaseAuth,
    http.Client? httpClient,
    bool? enableRemoteRest,
  })  : _httpClient = httpClient ?? http.Client(),
        _enableRemoteRest =
            enableRemoteRest ?? (firebaseAuth != null || httpClient != null) {
    _localRides.addAll(MockData.initialRides);
    _loadCustomRidesFromStorage();
  }

  /// Hydrates persisted custom rides from SharedPreferences on non-web platforms.
  Future<void> hydrateFromDisk() async {
    if (kIsWeb) {
      _loadCustomRidesFromStorage();
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        _mergeCustomRidesJson(raw);
      }
    } catch (e) {
      debugPrint('Error hydrating custom rides on mobile: $e');
    }
  }

  void _mergeCustomRidesJson(String raw) {
    final List<dynamic> decoded = jsonDecode(raw);
    final validCustomIds = <String>{};
    for (final item in decoded) {
      final ride = RideModel.fromMap(Map<String, dynamic>.from(item));
      validCustomIds.add(ride.rideId);
      final idx = _localRides.indexWhere((r) => r.rideId == ride.rideId);
      if (idx == -1) {
        _localRides.insert(0, ride);
      } else {
        _localRides[idx] = ride;
      }
    }
    _localRides.removeWhere((r) =>
        !MockData.initialRides.any((m) => m.rideId == r.rideId) &&
        !validCustomIds.contains(r.rideId));
  }

  Map<String, dynamic> _rideToFirestoreFields(RideModel r) {
    final fields = <String, dynamic>{
      'rideId': {'stringValue': r.rideId},
      'driverId': {'stringValue': r.driverId},
      'driverName': {'stringValue': r.driverName},
      'driverPhone': {'stringValue': r.driverPhone},
      'carModel': {'stringValue': r.carModel},
      'originCity': {'stringValue': r.originCity},
      'destinationCity': {'stringValue': r.destinationCity},
      'pickupPoint': {'stringValue': r.pickupPoint},
      'dropPoint': {'stringValue': r.dropPoint},
      'departureTime': {'stringValue': r.departureTime.toIso8601String()},
      'totalSeats': {'integerValue': r.totalSeats.toString()},
      'availableSeats': {'integerValue': r.availableSeats.toString()},
      'pricePerSeat': {'doubleValue': r.pricePerSeat},
      'notes': {'stringValue': r.notes},
      'status': {'stringValue': r.status},
      'createdAt': {'stringValue': r.createdAt.toIso8601String()},
    };
    if (r.pickupLat != null) fields['pickupLat'] = {'doubleValue': r.pickupLat};
    if (r.pickupLon != null) fields['pickupLon'] = {'doubleValue': r.pickupLon};
    if (r.dropLat != null) fields['dropLat'] = {'doubleValue': r.dropLat};
    if (r.dropLon != null) fields['dropLon'] = {'doubleValue': r.dropLon};
    return fields;
  }

  Map<String, dynamic> _rideToFirestoreRest(RideModel r) =>
      {'fields': _rideToFirestoreFields(r)};

  RideModel? _firestoreDocToRide(Map<String, dynamic> doc) {
    try {
      final fields = doc['fields'] as Map<String, dynamic>? ?? {};
      String getString(String key, [String def = '']) =>
          (fields[key]?['stringValue'] as String?) ?? def;
      int getInt(String key, [int def = 0]) {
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

      return RideModel(
        rideId: getString('rideId', docId),
        driverId: getString('driverId'),
        driverName: getString('driverName'),
        driverPhone: getString('driverPhone'),
        carModel: getString('carModel'),
        originCity: getString('originCity'),
        destinationCity: getString('destinationCity'),
        pickupPoint: getString('pickupPoint'),
        dropPoint: getString('dropPoint'),
        pickupLat: fields.containsKey('pickupLat') ? getDouble('pickupLat') : null,
        pickupLon: fields.containsKey('pickupLon') ? getDouble('pickupLon') : null,
        dropLat: fields.containsKey('dropLat') ? getDouble('dropLat') : null,
        dropLon: fields.containsKey('dropLon') ? getDouble('dropLon') : null,
        departureTime:
            DateTime.tryParse(getString('departureTime')) ?? DateTime.now(),
        totalSeats: getInt('totalSeats', 3),
        availableSeats: getInt('availableSeats', 3),
        pricePerSeat: getDouble('pricePerSeat', 200.0),
        notes: getString('notes'),
        status: getString('status', 'scheduled'),
        createdAt:
            DateTime.tryParse(getString('createdAt')) ?? DateTime.now(),
      );
    } catch (e) {
      debugPrint('Error parsing firestore doc: $e');
      return null;
    }
  }

  void _loadCustomRidesFromStorage() {
    if (!kIsWeb) return;
    try {
      final raw = PlatformStorage.getItem(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        _mergeCustomRidesJson(raw);
      }
    } catch (e) {
      debugPrint('Error loading custom rides from storage: $e');
    }
  }

  void _persistCustomRidesToStorage() {
    try {
      final custom = _localRides
          .where((r) => !MockData.initialRides.any((m) => m.rideId == r.rideId))
          .map((r) => r.toMap())
          .toList();
      final encoded = jsonEncode(custom);
      if (kIsWeb) {
        PlatformStorage.setItem(_storageKey, encoded);
      } else {
        SharedPreferences.getInstance().then((prefs) {
          prefs.setString(_storageKey, encoded);
        }).catchError((_) {});
      }
    } catch (e) {
      debugPrint('Error saving custom rides to storage: $e');
    }
  }

  List<RideModel> get localRides {
    _loadCustomRidesFromStorage();
    return List.unmodifiable(_localRides);
  }

  /// Uses real Firestore snapshot listener when [firestore] is initialized;
  /// falls back to a throttled stream only in offline/REST-only environments.
  Stream<List<RideModel>> get ridesStream {
    final db = firestore;
    if (db != null) {
      return db.collection('rides').snapshots().map((snapshot) {
        for (final d in snapshot.docs) {
          final ride = RideModel.fromMap(d.data(), docId: d.id);
          _upsertLocalRide(ride);
        }
        _persistCustomRidesToStorage();
        _localRides.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return List<RideModel>.from(_localRides);
      });
    }
    if (!_enableRemoteRest) {
      return Stream.value(List<RideModel>.from(_localRides));
    }
    return Stream.periodic(const Duration(seconds: 15))
        .asyncMap((_) => getAllRides());
  }

  void _upsertLocalRide(RideModel ride) {
    final idx = _localRides.indexWhere((r) => r.rideId == ride.rideId);
    if (idx == -1) {
      _localRides.add(ride);
    } else {
      _localRides[idx] = ride;
    }
  }

  /// Get ALL rides (scheduled, ongoing, completed) merging Firestore + local storage.
  Future<List<RideModel>> getAllRides() async {
    _loadCustomRidesFromStorage();

    // 1. Prefer live Cloud Firestore SDK when available
    final db = firestore;
    if (db != null) {
      try {
        final snapshot = await db.collection('rides').get();
        if (snapshot.docs.isNotEmpty) {
          for (final d in snapshot.docs) {
            _upsertLocalRide(RideModel.fromMap(d.data(), docId: d.id));
          }
          _persistCustomRidesToStorage();
        }
      } catch (e) {
        debugPrint('Firestore SDK fetch error in getAllRides: $e');
      }
    } else if (_enableRemoteRest) {
      // 2. Authenticated Cloud Firestore REST API fallback
      try {
        final headers = await FirebaseConfig.authHeaders(firebaseAuth, jsonContent: false);
        final resp = await _httpClient.get(
          Uri.parse('$_baseUrl?key=$_apiKey'),
          headers: headers,
        );
        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final docs = data['documents'] as List<dynamic>? ?? [];
          for (final d in docs) {
            final ride = _firestoreDocToRide(d as Map<String, dynamic>);
            if (ride != null) {
              _upsertLocalRide(ride);
            }
          }
          _persistCustomRidesToStorage();
        } else if (resp.statusCode >= 400) {
          debugPrint('Firestore REST getAllRides error: ${resp.statusCode}');
        }
      } catch (e) {
        debugPrint('Firestore REST fetch error in getAllRides: $e');
      }
    }

    _localRides.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<RideModel>.from(_localRides);
  }

  /// Get bookable rides (scheduled with availableSeats > 0) for passenger search
  Future<List<RideModel>> getAvailableRides() async {
    final all = await getAllRides();
    return all.where((r) => r.status == 'scheduled' && r.availableSeats > 0).toList();
  }

  Future<List<RideModel>> searchRides({
    required String origin,
    required String destination,
    DateTime? date,
  }) async {
    // 1. Strictly enforce Token Bucket Rate Limiting against search scraping
    if (!searchRateLimiter.tryAcquire()) {
      throw RateLimitExceededException(
        'Too many ride searches in a short window. Please wait a moment and try again.',
      );
    }

    final originClean = origin.trim().toLowerCase();
    final destClean = destination.trim().toLowerCase();
    final dateKey = date != null ? '${date.year}-${date.month}-${date.day}' : 'any';
    final cacheKey = '${originClean}_${destClean}_$dateKey';

    // 2. Cache-Aside Multi-Tier Search Retrieval
    return searchCache.getOrFetch(cacheKey, () async {
      final allRides = await getAvailableRides();
      return allRides.where((ride) {
        final matchesOrigin = originClean.isEmpty ||
            ride.originCity.toLowerCase().contains(originClean) ||
            ride.pickupPoint.toLowerCase().contains(originClean);

        final matchesDest = destClean.isEmpty ||
            ride.destinationCity.toLowerCase().contains(destClean) ||
            ride.dropPoint.toLowerCase().contains(destClean);

        bool matchesDate = true;
        if (date != null) {
          matchesDate = ride.departureTime.year == date.year &&
              ride.departureTime.month == date.month &&
              ride.departureTime.day == date.day;
        }

        return matchesOrigin && matchesDest && matchesDate;
      }).toList();
    });
  }

  Future<RideModel> postRide(RideModel newRide) async {
    final db = firestore;
    if (db != null) {
      await db.collection('rides').doc(newRide.rideId).set(newRide.toMap());
    } else if (_enableRemoteRest) {
      try {
        await firestoreCircuitBreaker.execute(() async {
          final url = '$_baseUrl/${newRide.rideId}?key=$_apiKey';
          final headers = await FirebaseConfig.authHeaders(firebaseAuth);
          final resp = await _httpClient.patch(
            Uri.parse(url),
            headers: headers,
            body: jsonEncode(_rideToFirestoreRest(newRide)),
          );
          if (resp.statusCode >= 400 && resp.statusCode < 500) {
            throw FirestoreHttpException(
              statusCode: resp.statusCode,
              body: resp.body,
              operation: 'postRide',
            );
          }
          if (resp.statusCode >= 500) {
            throw FirestoreHttpException(
              statusCode: resp.statusCode,
              body: resp.body,
              operation: 'postRide',
            );
          }
        });
      } on FirestoreHttpException catch (e) {
        if (e.isClientError) rethrow;
        await OfflineOutboxQueue().enqueue(
          type: 'post_ride',
          payload: newRide.toMap(),
        );
      } catch (e) {
        debugPrint('Network/Circuit failure posting ride, queued in outbox: $e');
        await OfflineOutboxQueue().enqueue(
          type: 'post_ride',
          payload: newRide.toMap(),
        );
      }
    }

    _upsertLocalRide(newRide);
    _persistCustomRidesToStorage();
    searchCache.clear();
    return newRide;
  }

  /// Atomically reserves [seatsToBook] seats on [rideId].
  ///
  /// Uses a per-ride serialized queue locally, a Firestore Transaction when
  /// [firestore] is configured, or an optimistic-concurrency `updateTime`
  /// `:commit` precondition over REST.
  Future<bool> bookSeats(String rideId, int seatsToBook) async {
    if (seatsToBook <= 0) return false;

    final previous = _seatLocks[rideId] ?? Future.value();
    final completer = Completer<void>();
    _seatLocks[rideId] = completer.future;

    try {
      await previous;
      return await _bookSeatsSynchronized(rideId, seatsToBook);
    } finally {
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
  }

  Future<bool> _bookSeatsSynchronized(String rideId, int seatsToBook) async {
    final db = firestore;
    if (db != null) {
      final docRef = db.collection('rides').doc(rideId);
      final committed = await db.runTransaction<bool>((tx) async {
        final snap = await tx.get(docRef);
        if (!snap.exists || snap.data() == null) return false;
        final remoteRide = RideModel.fromMap(snap.data()!, docId: snap.id);
        if (remoteRide.status != 'scheduled' ||
            remoteRide.availableSeats < seatsToBook) {
          return false;
        }
        tx.update(docRef, {
          'availableSeats': remoteRide.availableSeats - seatsToBook,
        });
        return true;
      });
      if (!committed) return false;
    } else if (_enableRemoteRest) {
      final headers = await FirebaseConfig.authHeaders(firebaseAuth);
      final getResp = await _httpClient.get(
        Uri.parse('$_baseUrl/$rideId?key=$_apiKey'),
        headers: headers,
      );
      if (getResp.statusCode == 404) return false;
      if (getResp.statusCode >= 400) {
        throw FirestoreHttpException(
          statusCode: getResp.statusCode,
          body: getResp.body,
          operation: 'bookSeats:read',
        );
      }

      final doc = jsonDecode(getResp.body) as Map<String, dynamic>;
      final ride = _firestoreDocToRide(doc);
      if (ride == null ||
          ride.status != 'scheduled' ||
          ride.availableSeats < seatsToBook) {
        return false;
      }

      final newAvailable = ride.availableSeats - seatsToBook;
      final updateTime = doc['updateTime'] as String?;
      final docPath =
          'projects/${FirebaseConfig.projectId}/databases/(default)/documents/rides/$rideId';

      final writeOp = <String, dynamic>{
        'update': {
          'name': docPath,
          'fields': {
            ..._rideToFirestoreFields(ride.copyWith(availableSeats: newAvailable)),
          },
        },
        'updateMask': {
          'fieldPaths': ['availableSeats']
        },
        if (updateTime != null && updateTime.isNotEmpty)
          'currentDocument': {'updateTime': updateTime}
        else
          'currentDocument': {'exists': true},
      };

      final commitResp = await _httpClient.post(
        Uri.parse('${FirebaseConfig.commitUrl()}?key=$_apiKey'),
        headers: headers,
        body: jsonEncode({'writes': [writeOp]}),
      );
      if (commitResp.statusCode == 409) {
        // Concurrent booking modified the document first
        return false;
      }
      if (commitResp.statusCode >= 400) {
        throw FirestoreHttpException(
          statusCode: commitResp.statusCode,
          body: commitResp.body,
          operation: 'bookSeats:commit',
        );
      }
    }

    // Local synchronized update
    final index = _localRides.indexWhere((r) => r.rideId == rideId);
    if (index != -1) {
      if (_localRides[index].availableSeats < seatsToBook) {
        return false;
      }
      _localRides[index] = _localRides[index].copyWith(
        availableSeats: _localRides[index].availableSeats - seatsToBook,
      );
      _persistCustomRidesToStorage();
      searchCache.clear();
      return true;
    }
    searchCache.clear();
    return true;
  }

  Future<List<RideModel>> getRidesByDriver(String driverId, [String? driverName]) async {
    final all = await getAllRides();
    return all.where((r) {
      if (r.driverId == driverId) return true;
      if (driverName != null && driverName.isNotEmpty) {
        return r.driverName.toLowerCase().contains(driverName.toLowerCase());
      }
      return false;
    }).toList();
  }

  Future<bool> updateRideStatus(String rideId, String newStatus) async {
    final db = firestore;
    if (db != null) {
      await db.collection('rides').doc(rideId).update({'status': newStatus});
    } else if (_enableRemoteRest) {
      try {
        final url = '$_baseUrl/$rideId?updateMask.fieldPaths=status&key=$_apiKey';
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
            operation: 'updateRideStatus',
          );
        }
        if (resp.statusCode >= 500) {
          throw FirestoreHttpException(
            statusCode: resp.statusCode,
            body: resp.body,
            operation: 'updateRideStatus',
          );
        }
      } on FirestoreHttpException catch (e) {
        if (e.isClientError) rethrow;
        await OfflineOutboxQueue().enqueue(
          type: 'update_ride_status',
          payload: {'rideId': rideId, 'status': newStatus},
        );
      } catch (_) {
        await OfflineOutboxQueue().enqueue(
          type: 'update_ride_status',
          payload: {'rideId': rideId, 'status': newStatus},
        );
      }
    }

    final index = _localRides.indexWhere((r) => r.rideId == rideId);
    if (index != -1) {
      _localRides[index] = _localRides[index].copyWith(status: newStatus);
      _persistCustomRidesToStorage();
      searchCache.clear();
      return true;
    }
    searchCache.clear();
    return true;
  }

  Future<bool> deleteRide(String rideId) async {
    final db = firestore;
    if (db != null) {
      await db.collection('rides').doc(rideId).delete();
    } else if (_enableRemoteRest) {
      final url = '$_baseUrl/$rideId?key=$_apiKey';
      final headers = await FirebaseConfig.authHeaders(firebaseAuth, jsonContent: false);
      final resp = await _httpClient.delete(Uri.parse(url), headers: headers);
      if (resp.statusCode >= 400 && resp.statusCode != 404) {
        throw FirestoreHttpException(
          statusCode: resp.statusCode,
          body: resp.body,
          operation: 'deleteRide',
        );
      }
    }

    _localRides.removeWhere((r) => r.rideId == rideId);
    _persistCustomRidesToStorage();
    searchCache.clear();
    return true;
  }

  /// Replays a single ride mutation from [OfflineOutboxQueue].
  Future<bool> replayMutation(OutboxMutation mutation) async {
    try {
      switch (mutation.type) {
        case 'post_ride':
          final ride = RideModel.fromMap(mutation.payload);
          if (firestore != null) {
            await firestore!.collection('rides').doc(ride.rideId).set(ride.toMap());
            return true;
          }
          if (!_enableRemoteRest) return true;
          final headers = await FirebaseConfig.authHeaders(firebaseAuth);
          final resp = await _httpClient.patch(
            Uri.parse('$_baseUrl/${ride.rideId}?key=$_apiKey'),
            headers: headers,
            body: jsonEncode(_rideToFirestoreRest(ride)),
          );
          return resp.statusCode >= 200 && resp.statusCode < 300;
        case 'update_ride_status':
          final rideId = mutation.payload['rideId'] as String?;
          final status = mutation.payload['status'] as String?;
          if (rideId == null || status == null) return false;
          if (firestore != null) {
            await firestore!.collection('rides').doc(rideId).update({'status': status});
            return true;
          }
          if (!_enableRemoteRest) return true;
          final headers = await FirebaseConfig.authHeaders(firebaseAuth);
          final resp = await _httpClient.patch(
            Uri.parse('$_baseUrl/$rideId?updateMask.fieldPaths=status&key=$_apiKey'),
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

  Future<int> seedSampleRidesToFirestore() async {
    final db = firestore;
    if (db == null) return 0;
    int count = 0;
    for (final ride in _localRides) {
      await db.collection('rides').doc(ride.rideId).set(ride.toMap());
      count++;
    }
    return count;
  }
}
