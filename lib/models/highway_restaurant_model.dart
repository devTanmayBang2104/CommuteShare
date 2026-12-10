/// CommuteShare Highway Restaurant Model
/// Represents real verified restaurants, dhabas, food malls, and cafes along carpool routes.
class HighwayRestaurantModel {
  final String id;
  final String name;
  final String routeCorridor;
  final String highwayName;
  final String location;
  final String city;
  final double lat;
  final double lon;
  final double rating;
  final int ratingCount;
  final String cuisine;
  final List<String> specialties;
  final String priceRange; // '₹', '₹₹', '₹₹₹'
  final String avgCostForTwo;
  final String openingHours;
  final List<String> amenities;
  final String phoneNumber;
  final bool isPureVeg;
  final bool hasEvCharging;
  final bool isOpen24Hours;
  final bool hasCleanWashroom;
  final bool isPetFriendly;

  const HighwayRestaurantModel({
    required this.id,
    required this.name,
    required this.routeCorridor,
    required this.highwayName,
    required this.location,
    required this.city,
    required this.lat,
    required this.lon,
    required this.rating,
    required this.ratingCount,
    required this.cuisine,
    required this.specialties,
    required this.priceRange,
    required this.avgCostForTwo,
    required this.openingHours,
    required this.amenities,
    required this.phoneNumber,
    required this.isPureVeg,
    required this.hasEvCharging,
    required this.isOpen24Hours,
    required this.hasCleanWashroom,
    this.isPetFriendly = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'routeCorridor': routeCorridor,
      'highwayName': highwayName,
      'location': location,
      'city': city,
      'lat': lat,
      'lon': lon,
      'rating': rating,
      'ratingCount': ratingCount,
      'cuisine': cuisine,
      'specialties': specialties,
      'priceRange': priceRange,
      'avgCostForTwo': avgCostForTwo,
      'openingHours': openingHours,
      'amenities': amenities,
      'phoneNumber': phoneNumber,
      'isPureVeg': isPureVeg,
      'hasEvCharging': hasEvCharging,
      'isOpen24Hours': isOpen24Hours,
      'hasCleanWashroom': hasCleanWashroom,
      'isPetFriendly': isPetFriendly,
    };
  }

  factory HighwayRestaurantModel.fromMap(Map<String, dynamic> map) {
    return HighwayRestaurantModel(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      routeCorridor: map['routeCorridor'] ?? '',
      highwayName: map['highwayName'] ?? '',
      location: map['location'] ?? '',
      city: map['city'] ?? '',
      lat: (map['lat'] as num?)?.toDouble() ?? 0.0,
      lon: (map['lon'] as num?)?.toDouble() ?? 0.0,
      rating: (map['rating'] as num?)?.toDouble() ?? 4.0,
      ratingCount: (map['ratingCount'] as num?)?.toInt() ?? 100,
      cuisine: map['cuisine'] ?? '',
      specialties: List<String>.from(map['specialties'] ?? const []),
      priceRange: map['priceRange'] ?? '₹₹',
      avgCostForTwo: map['avgCostForTwo'] ?? '₹400',
      openingHours: map['openingHours'] ?? '24 Hours',
      amenities: List<String>.from(map['amenities'] ?? const []),
      phoneNumber: map['phoneNumber'] ?? '',
      isPureVeg: map['isPureVeg'] ?? false,
      hasEvCharging: map['hasEvCharging'] ?? false,
      isOpen24Hours: map['isOpen24Hours'] ?? false,
      hasCleanWashroom: map['hasCleanWashroom'] ?? true,
      isPetFriendly: map['isPetFriendly'] ?? false,
    );
  }
}
