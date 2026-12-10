import 'dart:math';
import '../models/ride_preferences_models.dart';
import '../models/ride_model.dart';

class RidePreferencesService {
  static final RidePreferencesService _instance = RidePreferencesService._internal();
  factory RidePreferencesService() => _instance;
  RidePreferencesService._internal();

  final Map<String, RidePreferencesModel> _preferencesDb = {};

  void initializeDefaults() {
    if (_preferencesDb.isNotEmpty) return;

    _preferencesDb['ride_mumbai_pune_1'] = const RidePreferencesModel(
      preferenceId: 'pref_mum_pun_1',
      rideId: 'ride_mumbai_pune_1',
      isLadiesOnly: false,
      luggageCapacity: 'standard',
      isQuietRide: true,
      allowsPets: false,
      acSetting: 'full_ac',
      customGuidelines: 'Mask optional. Soft acoustic music playing.',
    );

    _preferencesDb['ride_pune_mumbai_pink'] = const RidePreferencesModel(
      preferenceId: 'pref_pink_01',
      rideId: 'ride_pune_mumbai_pink',
      isLadiesOnly: true,
      luggageCapacity: 'standard',
      isQuietRide: true,
      allowsPets: true,
      acSetting: 'full_ac',
      customGuidelines: 'Pink Pool — Verified Women-Only Carpool with verified female driver.',
    );

    _preferencesDb['ride_pune_latur_1'] = const RidePreferencesModel(
      preferenceId: 'pref_pun_lat_1',
      rideId: 'ride_pune_latur_1',
      isLadiesOnly: false,
      luggageCapacity: 'heavy',
      isQuietRide: false,
      allowsPets: false,
      acSetting: 'mild_ac',
      customGuidelines: 'Luggage boot space available for large bags.',
    );
  }

  RidePreferencesModel getPreferencesForRide(String rideId) {
    initializeDefaults();
    if (_preferencesDb.containsKey(rideId)) {
      return _preferencesDb[rideId]!;
    }

    final fallback = RidePreferencesModel(
      preferenceId: 'pref_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(999)}',
      rideId: rideId,
      isLadiesOnly: false,
      luggageCapacity: 'standard',
      isQuietRide: true,
      allowsPets: false,
      acSetting: 'full_ac',
    );
    _preferencesDb[rideId] = fallback;
    return fallback;
  }

  void savePreferences(RidePreferencesModel preferences) {
    _preferencesDb[preferences.rideId] = preferences;
  }

  /// Filters a list of rides based on passenger comfort, luggage, and safety criteria
  List<RideModel> filterRidesByPreferences({
    required List<RideModel> allRides,
    bool requireLadiesOnly = false,
    bool requireQuietRide = false,
    bool requirePetFriendly = false,
    String? minLuggageCapacity,
  }) {
    initializeDefaults();

    return allRides.where((ride) {
      final prefs = getPreferencesForRide(ride.rideId);

      if (requireLadiesOnly && !prefs.isLadiesOnly) {
        return false;
      }
      if (requireQuietRide && !prefs.isQuietRide) {
        return false;
      }
      if (requirePetFriendly && !prefs.allowsPets) {
        return false;
      }
      if (minLuggageCapacity != null && minLuggageCapacity == 'heavy') {
        if (prefs.luggageCapacity != 'heavy') return false;
      }

      return true;
    }).toList();
  }
}
