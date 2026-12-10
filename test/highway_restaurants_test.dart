import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/models/highway_restaurant_model.dart';
import 'package:commute_share/services/highway_restaurant_service.dart';

void main() {
  group('Enterprise Highway Restaurant & Route Pitstop Suite (200 Real Eateries)', () {
    test('1. Verified exactly 200 real highway restaurants cataloged', () {
      final all = HighwayRestaurantService.getAllRestaurants();
      expect(all.length, 200, reason: 'Expected exactly 200 verified real restaurants');
      expect(HighwayRestaurantService.totalCount, 200);
    });

    test('2. Uniqueness and ID integrity across all 200 establishments', () {
      final all = HighwayRestaurantService.getAllRestaurants();
      final ids = <String>{};
      final names = <String>{};

      for (final r in all) {
        expect(ids.contains(r.id), isFalse, reason: 'Duplicate restaurant ID: ${r.id}');
        ids.add(r.id);
        expect(r.name.trim().isNotEmpty, isTrue);
        names.add(r.name.trim());
      }

      expect(ids.length, 200);
      // All names are unique real establishments
      expect(names.length, 200);
    });

    test('3. Real Geographic Coordinates and Highway Metrics Integrity', () {
      final all = HighwayRestaurantService.getAllRestaurants();

      for (final r in all) {
        // Western India / Maharashtra corridor coordinate bounding box
        expect(r.lat, inInclusiveRange(15.0, 22.0), reason: '${r.name} invalid latitude');
        expect(r.lon, inInclusiveRange(72.5, 80.5), reason: '${r.name} invalid longitude');

        // Ratings between 4.0 and 5.0
        expect(r.rating, inInclusiveRange(4.0, 5.0), reason: '${r.name} invalid rating');
        expect(r.ratingCount, greaterThan(100), reason: '${r.name} rating count must be valid');

        // Signature specialties
        expect(r.specialties.length, greaterThanOrEqualTo(2), reason: '${r.name} must have at least 2 signature dishes');
        expect(r.amenities.isNotEmpty, isTrue, reason: '${r.name} must have listed amenities');
        expect(r.city.isNotEmpty, isTrue);
        expect(r.location.isNotEmpty, isTrue);
        expect(r.highwayName.isNotEmpty, isTrue);
        expect(r.phoneNumber.isNotEmpty, isTrue);
      }
    });

    test('4. Comprehensive Highway Corridors Coverage', () {
      final corridors = HighwayRestaurantService.getCorridors();
      expect(corridors.length, greaterThanOrEqualTo(10));

      final expectedCorridors = [
        'Mumbai ⇄ Pune Expressway',
        'Old Mumbai ⇄ Pune Highway',
        'Pune ⇄ Nashik (NH 60)',
        'Mumbai ⇄ Nashik (NH 160)',
        'Mumbai ⇄ Goa (NH 66)',
        'Pune ⇄ Kolhapur (NH 48)',
        'Mumbai ⇄ Alibaug Coastal',
        'Pune ⇄ Mahabaleshwar',
        'Pune ⇄ Solapur (NH 65)',
        'Samruddhi Mahamarg (Mumbai ⇄ Nagpur)',
        'Mumbai / Pune ⇄ Shirdi',
      ];

      for (final ec in expectedCorridors) {
        final matches = HighwayRestaurantService.getByCorridor(ec);
        expect(matches.isNotEmpty, isTrue, reason: 'Corridor $ec must have real restaurants');
        expect(matches.length, greaterThanOrEqualTo(10), reason: 'Corridor $ec must have at least 10 spots');
      }
    });

    test('5. Real Route Matching for Carpool Rides', () {
      // Mumbai to Pune ride
      final mumPun = HighwayRestaurantService.getRestaurantsForRide('Mumbai', 'Pune');
      expect(mumPun.isNotEmpty, isTrue);
      expect(mumPun.any((r) => r.name.contains('Datta Snacks')), isTrue);
      expect(mumPun.any((r) => r.name.contains('Food Mall Khalapur')), isTrue);
      expect(mumPun.any((r) => r.name.contains('Sunny Da Dhaba')), isTrue);

      // Pune to Nashik ride
      final punNas = HighwayRestaurantService.getRestaurantsForRide('Pune', 'Nashik');
      expect(punNas.isNotEmpty, isTrue);
      expect(punNas.any((r) => r.name.contains('Green Field')), isTrue);
      expect(punNas.any((r) => r.name.contains('Vighnaharta')), isTrue);

      // Mumbai to Goa ride
      final mumGoa = HighwayRestaurantService.getRestaurantsForRide('Mumbai', 'Goa');
      expect(mumGoa.isNotEmpty, isTrue);
      expect(mumGoa.any((r) => r.name.contains('Abhishek Chiplun') || r.name.contains('Visava Mahad')), isTrue);
      expect(mumGoa.any((r) => r.name.contains('Ritz Classic') || r.name.contains('Martin\'s Corner')), isTrue);

      // Pune to Mahabaleshwar ride
      final punMah = HighwayRestaurantService.getRestaurantsForRide('Pune', 'Mahabaleshwar');
      expect(punMah.isNotEmpty, isTrue);
      expect(punMah.any((r) => r.name.contains('Mapro Garden')), isTrue);
      expect(punMah.any((r) => r.name.contains('Bagicha Corner')), isTrue);

      // Samruddhi Mahamarg
      final nagpur = HighwayRestaurantService.getRestaurantsForRide('Mumbai', 'Nagpur');
      expect(nagpur.isNotEmpty, isTrue);
      expect(nagpur.any((r) => r.name.contains('Samruddhi Food Plaza')), isTrue);
    });

    test('6. Search by Signature Dish and Keyword Filtering', () {
      // Search for misal
      final misalResults = HighwayRestaurantService.search(query: 'misal');
      expect(misalResults.isNotEmpty, isTrue);
      expect(misalResults.any((r) => r.name == 'Buvachi Misal' || r.name == 'Phadatare Misal Kolhapur' || r.name == 'Sadhana Chulivarchi Misal'), isTrue);

      // Search for strawberry
      final strawberryResults = HighwayRestaurantService.search(query: 'strawberry');
      expect(strawberryResults.isNotEmpty, isTrue);
      expect(strawberryResults.any((r) => r.name == 'Mapro Garden'), isTrue);

      // Search for biryani
      final biryaniResults = HighwayRestaurantService.search(query: 'biryani');
      expect(biryaniResults.isNotEmpty, isTrue);
    });

    test('7. Amenity Filters (Pure Veg, EV Charging, 24/7, 4.5+ Rating)', () {
      final all = HighwayRestaurantService.getAllRestaurants();

      // Pure Veg
      final veg = HighwayRestaurantService.search(pureVegOnly: true);
      expect(veg.isNotEmpty, isTrue);
      expect(veg.every((r) => r.isPureVeg), isTrue);

      // EV Charging
      final ev = HighwayRestaurantService.search(evChargingOnly: true);
      expect(ev.isNotEmpty, isTrue);
      expect(ev.every((r) => r.hasEvCharging), isTrue);

      // 24 Hours Open
      final h24 = HighwayRestaurantService.search(open24HoursOnly: true);
      expect(h24.isNotEmpty, isTrue);
      expect(h24.every((r) => r.isOpen24Hours), isTrue);

      // Rating 4.5+
      final topRated = HighwayRestaurantService.search(minRating45: true);
      expect(topRated.isNotEmpty, isTrue);
      expect(topRated.every((r) => r.rating >= 4.5), isTrue);
    });

    test('8. Model Serialization and Deserialization Round-Trip', () {
      final sample = HighwayRestaurantService.getAllRestaurants().first;
      final map = sample.toMap();

      expect(map['id'], sample.id);
      expect(map['name'], sample.name);
      expect(map['routeCorridor'], sample.routeCorridor);
      expect(map['highwayName'], sample.highwayName);
      expect(map['lat'], sample.lat);
      expect(map['lon'], sample.lon);
      expect(map['specialties'], sample.specialties);

      final restored = HighwayRestaurantModel.fromMap(map);
      expect(restored.id, sample.id);
      expect(restored.name, sample.name);
      expect(restored.routeCorridor, sample.routeCorridor);
      expect(restored.lat, sample.lat);
      expect(restored.specialties, sample.specialties);
      expect(restored.hasEvCharging, sample.hasEvCharging);
    });
  });
}
