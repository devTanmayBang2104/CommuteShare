/// Represents personalized comfort, safety, and baggage preferences for carpool rides
class RidePreferencesModel {
  final String preferenceId;
  final String rideId;
  final bool isLadiesOnly; // Women-Only "Pink Pool" verified commuter matching
  final String luggageCapacity; // 'compact', 'standard', 'heavy'
  final bool isQuietRide; // Minimal phone calls, silent cruising
  final bool allowsPets; // Pet-friendly carpool
  final String acSetting; // 'full_ac', 'mild_ac', 'natural_air'
  final bool permitsSmoking;
  final String customGuidelines;

  const RidePreferencesModel({
    required this.preferenceId,
    required this.rideId,
    this.isLadiesOnly = false,
    this.luggageCapacity = 'standard',
    this.isQuietRide = true,
    this.allowsPets = false,
    this.acSetting = 'full_ac',
    this.permitsSmoking = false,
    this.customGuidelines = 'Respect co-passenger comfort and highway safety.',
  });

  RidePreferencesModel copyWith({
    String? preferenceId,
    String? rideId,
    bool? isLadiesOnly,
    String? luggageCapacity,
    bool? isQuietRide,
    bool? allowsPets,
    String? acSetting,
    bool? permitsSmoking,
    String? customGuidelines,
  }) {
    return RidePreferencesModel(
      preferenceId: preferenceId ?? this.preferenceId,
      rideId: rideId ?? this.rideId,
      isLadiesOnly: isLadiesOnly ?? this.isLadiesOnly,
      luggageCapacity: luggageCapacity ?? this.luggageCapacity,
      isQuietRide: isQuietRide ?? this.isQuietRide,
      allowsPets: allowsPets ?? this.allowsPets,
      acSetting: acSetting ?? this.acSetting,
      permitsSmoking: permitsSmoking ?? this.permitsSmoking,
      customGuidelines: customGuidelines ?? this.customGuidelines,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'preferenceId': preferenceId,
      'rideId': rideId,
      'isLadiesOnly': isLadiesOnly,
      'luggageCapacity': luggageCapacity,
      'isQuietRide': isQuietRide,
      'allowsPets': allowsPets,
      'acSetting': acSetting,
      'permitsSmoking': permitsSmoking,
      'customGuidelines': customGuidelines,
    };
  }

  factory RidePreferencesModel.fromMap(Map<String, dynamic> map) {
    return RidePreferencesModel(
      preferenceId: map['preferenceId'] ?? '',
      rideId: map['rideId'] ?? '',
      isLadiesOnly: map['isLadiesOnly'] ?? false,
      luggageCapacity: map['luggageCapacity'] ?? 'standard',
      isQuietRide: map['isQuietRide'] ?? true,
      allowsPets: map['allowsPets'] ?? false,
      acSetting: map['acSetting'] ?? 'full_ac',
      permitsSmoking: map['permitsSmoking'] ?? false,
      customGuidelines: map['customGuidelines'] ?? '',
    );
  }
}
