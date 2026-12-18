import 'package:flutter/material.dart';
import '../models/ride_model.dart';
import '../services/ride_service.dart';

class RideProvider with ChangeNotifier {
  final RideService _rideService;
  List<RideModel> _rides = [];
  List<RideModel> _searchResults = [];
  bool _isLoading = false;
  String? _errorMessage;

  bool _isFiltered = false;
  String _lastOrigin = '';
  String _lastDestination = '';
  DateTime? _lastDate;

  RideProvider(this._rideService) {
    _initStream();
    loadRides();
  }

  void _initStream() {
    try {
      _rideService.ridesStream.listen((updatedRides) {
        if (updatedRides.isNotEmpty) {
          _rides = List.from(updatedRides);
          if (_isFiltered) {
            _reapplyFilter();
          } else {
            _searchResults = _rides
                .where((r) => r.status == 'scheduled' && r.availableSeats > 0)
                .toList();
          }
          notifyListeners();
        }
      });
    } catch (_) {}
  }

  void _reapplyFilter() {
    final originClean = _lastOrigin.trim().toLowerCase();
    final destClean = _lastDestination.trim().toLowerCase();

    _searchResults = _rides.where((ride) {
      if (ride.status != 'scheduled' || ride.availableSeats <= 0) return false;

      final matchesOrigin = originClean.isEmpty ||
          ride.originCity.toLowerCase().contains(originClean) ||
          ride.pickupPoint.toLowerCase().contains(originClean);

      final matchesDest = destClean.isEmpty ||
          ride.destinationCity.toLowerCase().contains(destClean) ||
          ride.dropPoint.toLowerCase().contains(destClean);

      bool matchesDate = true;
      if (_lastDate != null) {
        matchesDate = ride.departureTime.year == _lastDate!.year &&
            ride.departureTime.month == _lastDate!.month &&
            ride.departureTime.day == _lastDate!.day;
      }

      return matchesOrigin && matchesDest && matchesDate;
    }).toList();
  }

  List<RideModel> get rides => _rides;
  List<RideModel> get searchResults => _searchResults;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadRides() async {
    _isLoading = true;
    _isFiltered = false;
    _lastOrigin = '';
    _lastDestination = '';
    _lastDate = null;
    notifyListeners();
    try {
      final fetched = await _rideService.getAllRides();
      _rides = List.from(fetched);
      _searchResults = _rides
          .where((r) => r.status == 'scheduled' && r.availableSeats > 0)
          .toList();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchRides({
    required String origin,
    required String destination,
    DateTime? date,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _lastOrigin = origin;
    _lastDestination = destination;
    _lastDate = date;
    _isFiltered = origin.trim().isNotEmpty || destination.trim().isNotEmpty || date != null;
    notifyListeners();
    try {
      _searchResults = await _rideService.searchRides(
        origin: origin,
        destination: destination,
        date: date,
      );
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> postRide(RideModel newRide) async {
    _isLoading = true;
    notifyListeners();
    try {
      final created = await _rideService.postRide(newRide);
      _rides.insert(0, created);
      _searchResults.insert(0, created);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteRide(String rideId) async {
    _isLoading = true;
    notifyListeners();
    try {
      final ok = await _rideService.deleteRide(rideId);
      _rides.removeWhere((r) => r.rideId == rideId);
      _searchResults.removeWhere((r) => r.rideId == rideId);
      _isLoading = false;
      notifyListeners();
      return ok;
    } catch (_) {
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateRideStatus(String rideId, String newStatus) async {
    final success = await _rideService.updateRideStatus(rideId, newStatus);
    if (success) {
      final idx = _rides.indexWhere((r) => r.rideId == rideId);
      if (idx != -1) {
        _rides[idx] = _rides[idx].copyWith(status: newStatus);
      }
      final sIdx = _searchResults.indexWhere((r) => r.rideId == rideId);
      if (sIdx != -1) {
        _searchResults[sIdx] = _searchResults[sIdx].copyWith(status: newStatus);
      }
      notifyListeners();
    }
    return success;
  }

  Future<int> seedSampleRides() async {
    _isLoading = true;
    notifyListeners();
    final count = await _rideService.seedSampleRidesToFirestore();
    await loadRides();
    return count;
  }

  Future<bool> bookSeats(String rideId, int count) async {
    final success = await _rideService.bookSeats(rideId, count);
    if (success) {
      await loadRides();
    }
    return success;
  }
}
