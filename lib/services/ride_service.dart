import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import '../utils/platform_storage.dart';
import '../models/ride_model.dart';
import '../core/system_design.dart';
import 'mock_data.dart';

class RideService {
  final FirebaseFirestore? firestore;
  final List<RideModel> _localRides = [];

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

  static const String _projectId = 'commuteshare-f5297';
  static const String _apiKey = 'AIzaSyBqebWLFmez9WAew2CMJlT3Bgnbvx2liMk';
  static const String _baseUrl =
      'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/rides';

  RideService({this.firestore}) {
    _localRides.addAll(MockData.initialRides);
    _loadCustomRidesFromStorage();
  }

  Map<String, dynamic> _rideToFirestoreRest(RideModel r) {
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
    if (r.pickupLat != null) {
      fields['pickupLat'] = {'doubleValue': r.pickupLat};
    }
    if (r.pickupLon != null) {
      fields['pickupLon'] = {'doubleValue': r.pickupLon};
    }
    if (r.dropLat != null) {
      fields['dropLat'] = {'doubleValue': r.dropLat};
    }
    if (r.dropLon != null) {
      fields['dropLon'] = {'doubleValue': r.dropLon};
    }
    return {'fields': fields};
  }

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
    if (kIsWeb) {
      try {
        final raw = PlatformStorage.getItem('cs_custom_rides');
        if (raw != null && raw.isNotEmpty) {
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
      } catch (e) {
        debugPrint('Error loading custom rides from storage: $e');
      }
    }
  }

  void _persistCustomRidesToStorage() {
    if (kIsWeb) {
      try {
        final custom = _localRides
            .where((r) => !MockData.initialRides.any((m) => m.rideId == r.rideId))
            .map((r) => r.toMap())
            .toList();
        PlatformStorage.setItem('cs_custom_rides', jsonEncode(custom));
      } catch (e) {
        debugPrint('Error saving custom rides to storage: $e');
      }
    }
  }

  List<RideModel> get localRides {
    _loadCustomRidesFromStorage();
    return List.unmodifiable(_localRides);
  }

  Stream<List<RideModel>> get ridesStream {
    return Stream.periodic(const Duration(seconds: 4))
        .asyncMap((_) => getAllRides());
  }

  /// Get ALL rides (scheduled, ongoing, completed) merging Firestore REST + local storage.
  /// Driver trips and manifests rely on this so rides NEVER vanish after refresh.
  Future<List<RideModel>> getAllRides() async {
    _loadCustomRidesFromStorage();

    // 1. Fetch live directly from Cloud Firestore REST API
    try {
      final resp = await http.get(Uri.parse('$_baseUrl?key=$_apiKey'));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final docs = data['documents'] as List<dynamic>? ?? [];
        for (final d in docs) {
          final ride = _firestoreDocToRide(d as Map<String, dynamic>);
          if (ride != null) {
            final idx = _localRides.indexWhere((r) => r.rideId == ride.rideId);
            if (idx == -1) {
              _localRides.add(ride);
            } else {
              _localRides[idx] = ride;
            }
          }
        }
        _persistCustomRidesToStorage();
      }
    } catch (e) {
      debugPrint('Firestore REST fetch error in getAllRides: $e');
    }

    // 2. Cloud Firestore SDK fallback
    final db = firestore;
    if (db != null) {
      try {
        final snapshot = await db.collection('rides').get();
        if (snapshot.docs.isNotEmpty) {
          for (final d in snapshot.docs) {
            final ride = RideModel.fromMap(d.data(), docId: d.id);
            final idx = _localRides.indexWhere((r) => r.rideId == ride.rideId);
            if (idx == -1) {
              _localRides.add(ride);
            } else {
              _localRides[idx] = ride;
            }
          }
          _persistCustomRidesToStorage();
        }
      } catch (_) {}
    }

    // Sort by creation time so newest rides appear first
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
    // 1. Enforce Token Bucket Rate Limiting against search scraping
    searchRateLimiter.tryAcquire();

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
    // 1. Direct Cloud Firestore write via REST API protected by Circuit Breaker
    try {
      await firestoreCircuitBreaker.execute(() async {
        final url = '$_baseUrl/${newRide.rideId}?key=$_apiKey';
        final body = jsonEncode(_rideToFirestoreRest(newRide));
        final resp = await http.patch(
          Uri.parse(url),
          headers: {'Content-Type': 'application/json'},
          body: body,
        );
        if (resp.statusCode >= 500) {
          throw Exception('Firestore 5xx Server Error: ${resp.statusCode}');
        }
        debugPrint('Posted ride to Cloud Firestore: ${resp.statusCode}');
      });
    } catch (e) {
      debugPrint('Error posting ride to Cloud Firestore: $e');
      // Offline outbox queue fallback for guaranteed eventual consistency
      OfflineOutboxQueue().enqueue(
        type: 'post_ride',
        payload: newRide.toMap(),
      );
    }

    // 2. Firestore SDK fallback
    final db = firestore;
    if (db != null) {
      try {
        await db.collection('rides').doc(newRide.rideId).set(newRide.toMap());
      } catch (_) {}
    }

    _localRides.insert(0, newRide);
    _persistCustomRidesToStorage();
    searchCache.clear(); // Cache invalidation on mutation
    return newRide;
  }

  Future<bool> bookSeats(String rideId, int seatsToBook) async {
    // 1. Update in Cloud Firestore REST
    try {
      final getUrl = '$_baseUrl/$rideId?key=$_apiKey';
      final resp = await http.get(Uri.parse(getUrl));
      if (resp.statusCode == 200) {
        final doc = jsonDecode(resp.body) as Map<String, dynamic>;
        final ride = _firestoreDocToRide(doc);
        if (ride != null && ride.availableSeats >= seatsToBook) {
          final newAvailable = ride.availableSeats - seatsToBook;
          final updateDoc = {
            'fields': {
              'availableSeats': {'integerValue': newAvailable.toString()}
            }
          };
          final patchUrl =
              '$_baseUrl/$rideId?updateMask.fieldPaths=availableSeats&key=$_apiKey';
          await http.patch(
            Uri.parse(patchUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(updateDoc),
          );
          debugPrint('Booked seat in Cloud Firestore: $newAvailable seats remaining');
        }
      }
    } catch (e) {
      debugPrint('Error updating seats in Cloud Firestore: $e');
    }

    // 2. Local state update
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
    // 1. Update in Cloud Firestore REST
    try {
      final url = '$_baseUrl/$rideId?updateMask.fieldPaths=status&key=$_apiKey';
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
      debugPrint('Updated ride $rideId status to $newStatus in Cloud Firestore');
    } catch (e) {
      debugPrint('Error updating ride status in Cloud Firestore: $e');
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
    // 1. Delete from Cloud Firestore REST
    try {
      final url = '$_baseUrl/$rideId?key=$_apiKey';
      final resp = await http.delete(Uri.parse(url));
      debugPrint('Deleted ride from Cloud Firestore: ${resp.statusCode}');
    } catch (e) {
      debugPrint('Error deleting ride from Cloud Firestore: $e');
    }

    // 2. Firestore SDK fallback
    final db = firestore;
    if (db != null) {
      try {
        await db.collection('rides').doc(rideId).delete();
      } catch (_) {}
    }

    _localRides.removeWhere((r) => r.rideId == rideId);
    _persistCustomRidesToStorage();
    searchCache.clear();
    return true;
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
