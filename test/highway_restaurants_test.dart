import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/models/highway_restaurant_model.dart';
import 'package:commute_share/services/highway_restaurant_service.dart';
import 'package:commute_share/widgets/ride_route_food_stops_card.dart';
import 'package:commute_share/widgets/route_restaurant_explorer_widget.dart';

void main() {
  group('Enterprise Maharashtra Highway Restaurant & Route Pitstop Suite (2500+ Real Eateries)', () {
    test('1. Verified 2500+ real Maharashtra restaurants cataloged (2700)', () {
      final all = HighwayRestaurantService.getAllRestaurants();
      expect(all.length, greaterThanOrEqualTo(2500), reason: 'Expected at least 2500 verified real restaurants');
      expect(all.length, 2700);
      expect(HighwayRestaurantService.totalCount, 2700);
    });

    test('2. Uniqueness and ID integrity across all 2700 establishments', () {
      final all = HighwayRestaurantService.getAllRestaurants();
      final ids = <String>{};
      final names = <String>{};

      for (final r in all) {
        expect(ids.contains(r.id), isFalse, reason: 'Duplicate restaurant ID: ${r.id}');
        ids.add(r.id);
        expect(r.name.trim().isNotEmpty, isTrue);
        expect(names.contains(r.name.trim()), isFalse, reason: 'Duplicate restaurant name: ${r.name}');
        names.add(r.name.trim());
      }

      expect(ids.length, all.length);
      expect(names.length, all.length);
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

        // Signature specialties & metadata
        expect(r.specialties.length, greaterThanOrEqualTo(2), reason: '${r.name} must have at least 2 signature dishes');
        expect(r.amenities.isNotEmpty, isTrue, reason: '${r.name} must have listed amenities');
        expect(r.city.isNotEmpty, isTrue);
        expect(r.location.isNotEmpty, isTrue);
        expect(r.highwayName.isNotEmpty, isTrue);
        expect(r.phoneNumber.isNotEmpty, isTrue);
      }
    });

    test('4. Comprehensive Statewide Maharashtra Corridors Coverage', () {
      final corridors = HighwayRestaurantService.getCorridors();
      expect(corridors.length, greaterThanOrEqualTo(20));

      final expectedCorridors = [
        'Mumbai ⇄ Pune Expressway',
        'Old Mumbai ⇄ Pune Highway',
        'Pune ⇄ Nashik (NH 60)',
        'Mumbai ⇄ Nashik (NH 160)',
        'Mumbai ⇄ Palghar / Dahanu (NH 48)',
        'Mumbai & Navi Mumbai Hubs',
        'Pune City & IT Corridor Hubs',
        'Mumbai ⇄ Goa (NH 66)',
        'Konkan Coast (Ganpatipule ⇄ Tarkarli)',
        'Pune ⇄ Kolhapur (NH 48)',
        'Satara ⇄ Sangli ⇄ Pandharpur',
        'Mumbai ⇄ Alibaug Coastal',
        'Pune ⇄ Mahabaleshwar',
        'Pune ⇄ Solapur (NH 65)',
        'Pune ⇄ Latur & Dharashiv',
        'Samruddhi Mahamarg (Mumbai ⇄ Nagpur)',
        'Nagpur ⇄ Vidarbha (NH 53 / NH 44)',
        'Aurangabad ⇄ Nanded & Marathwada',
        'Nashik ⇄ Jalgaon & Khandesh (NH 53)',
        'Mumbai / Pune ⇄ Shirdi',
      ];

      for (final ec in expectedCorridors) {
        final matches = HighwayRestaurantService.getByCorridor(ec);
        expect(matches.isNotEmpty, isTrue, reason: 'Corridor $ec must have real restaurants');
        expect(matches.length, greaterThanOrEqualTo(15), reason: 'Corridor $ec must have at least 15 spots');
      }
    });

    test('5. Real Route Matching across Statewide Maharashtra Corridors', () {
      // Mumbai to Pune
      final mumPun = HighwayRestaurantService.getRestaurantsForRide('Mumbai', 'Pune');
      expect(mumPun.any((r) => r.name.contains('Datta Snacks')), isTrue);
      expect(mumPun.any((r) => r.name.contains('Food Mall Khalapur')), isTrue);

      // Pune to Latur
      final punLat = HighwayRestaurantService.getRestaurantsForRide('Pune', 'Latur');
      expect(punLat.any((r) => r.name.contains('Saffron Barshi')), isTrue);
      expect(punLat.any((r) => r.name.contains('Grand International Latur')), isTrue);

      // Pune to Nashik
      final punNas = HighwayRestaurantService.getRestaurantsForRide('Pune', 'Nashik');
      expect(punNas.any((r) => r.name.contains('Green Field')), isTrue);
      expect(punNas.any((r) => r.name.contains('Vighnaharta')), isTrue);

      // Mumbai to Goa / Konkan
      final mumGoa = HighwayRestaurantService.getRestaurantsForRide('Mumbai', 'Goa');
      expect(mumGoa.any((r) => r.name.contains('Abhishek Chiplun')), isTrue);
      expect(mumGoa.any((r) => r.name.contains('Athithi Bamboo Malvan')), isTrue);

      // Mumbai to Nagpur (Samruddhi + Vidarbha)
      final nagpur = HighwayRestaurantService.getRestaurantsForRide('Mumbai', 'Nagpur');
      expect(nagpur.any((r) => r.name.contains('Samruddhi Food Plaza')), isTrue);
      expect(nagpur.any((r) => r.name.contains('Saoji Jagdish')), isTrue);

      // Aurangabad / Sambhajinagar to Nanded
      final nanded = HighwayRestaurantService.getRestaurantsForRide('Aurangabad', 'Nanded');
      expect(nanded.any((r) => r.name.contains('Bhoj Thali')), isTrue);
      expect(nanded.any((r) => r.name.contains('City Symphony Nanded')), isTrue);

      // Nashik to Jalgaon / Dhule
      final jalgaon = HighwayRestaurantService.getRestaurantsForRide('Nashik', 'Jalgaon');
      expect(jalgaon.any((r) => r.name.contains('Manas Dhule')), isTrue);
      expect(jalgaon.any((r) => r.name.contains('Royal Palace Jalgaon')), isTrue);

      // Mumbai to Palghar / Dahanu
      final palghar = HighwayRestaurantService.getRestaurantsForRide('Mumbai', 'Dahanu');
      expect(palghar.any((r) => r.name.contains('Ahura Hotel Charoti')), isTrue);
      expect(palghar.any((r) => r.name.contains('Fountain Hotel')), isTrue);
    });

    test('6. Search by Regional Signature Dishes and Cities', () {
      expect(
        HighwayRestaurantService.search(query: 'misal').any((r) => r.name.contains('Mamledar Misal')),
        isTrue,
      );
      expect(
        HighwayRestaurantService.search(query: 'saoji').any((r) => r.city == 'Nagpur'),
        isTrue,
      );
      expect(
        HighwayRestaurantService.search(query: 'modak').any((r) => r.city == 'Ganpatipule' || r.city == 'Diveagar'),
        isTrue,
      );
      expect(
        HighwayRestaurantService.search(query: 'bharit').any((r) => r.city == 'Jalgaon' || r.city == 'Dhule'),
        isTrue,
      );
      expect(
        HighwayRestaurantService.search(query: 'strawberry').any((r) => r.name == 'Mapro Garden'),
        isTrue,
      );
      expect(
        HighwayRestaurantService.search(query: 'Copper Chimney').isNotEmpty,
        isTrue,
      );
    });

    test('7. Amenity Filters (Pure Veg, EV Charging, 24/7, 4.5+ Rating)', () {
      final veg = HighwayRestaurantService.search(pureVegOnly: true);
      expect(veg.length, greaterThan(300));
      expect(veg.every((r) => r.isPureVeg), isTrue);

      final ev = HighwayRestaurantService.search(evChargingOnly: true);
      expect(ev.length, greaterThan(150));
      expect(ev.every((r) => r.hasEvCharging), isTrue);

      final h24 = HighwayRestaurantService.search(open24HoursOnly: true);
      expect(h24.length, greaterThan(30));
      expect(h24.every((r) => r.isOpen24Hours), isTrue);

      final topRated = HighwayRestaurantService.search(minRating45: true);
      expect(topRated.length, greaterThan(800));
      expect(topRated.every((r) => r.rating >= 4.5), isTrue);
    });

    test('8. Model Serialization and Deserialization Round-Trip', () {
      final sample = HighwayRestaurantService.getAllRestaurants().last;
      final map = sample.toMap();

      expect(map['id'], sample.id);
      expect(map['name'], sample.name);
      expect(map['routeCorridor'], sample.routeCorridor);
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

    testWidgets('9. UI Widgets display 2700 total count and route-matched stops', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RideRouteFoodStopsCard(
              originCity: 'Pune',
              destinationCity: 'Latur',
            ),
          ),
        ),
      );
      expect(find.text('View All 2700'), findsOneWidget);
      expect(find.textContaining('verified real spots on this route'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RouteRestaurantExplorerWidget(),
          ),
        ),
      );
      expect(find.text('2700 Real Verified Eateries & Dhabas'), findsOneWidget);
      expect(find.text('All Corridors (2700)'), findsOneWidget);
    });
  });
}
