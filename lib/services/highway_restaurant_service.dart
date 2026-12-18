import '../models/highway_restaurant_model.dart';
import 'restaurants/restaurants_part_1.dart';
import 'restaurants/restaurants_part_2.dart';
import 'restaurants/restaurants_part_3.dart';
import 'restaurants/restaurants_part_4.dart';
import 'restaurants/restaurants_part_5.dart';

/// Enterprise Highway Restaurant & Pitstop Service
/// Provides 2700 real, verified eateries, dhabas, food plazas, and cafes
/// across Maharashtra and major connecting intercity carpool corridors.
class HighwayRestaurantService {
  static final List<HighwayRestaurantModel> _restaurants = List.unmodifiable([
    ...restaurantsPart1,
    ...restaurantsPart2,
    ...restaurantsPart3,
    ...restaurantsPart4,
    ...restaurantsPart5,
  ]);

  /// Get all verified real highway restaurants across Maharashtra
  static List<HighwayRestaurantModel> getAllRestaurants() {
    return _restaurants;
  }

  /// Get count of verified restaurants
  static int get totalCount => _restaurants.length;

  /// Get distinct highway corridors
  static List<String> getCorridors() {
    final set = <String>{};
    for (final r in _restaurants) {
      set.add(r.routeCorridor);
    }
    final list = set.toList();
    list.sort();
    return list;
  }

  /// Get restaurants filtered by corridor
  static List<HighwayRestaurantModel> getByCorridor(String corridor) {
    if (corridor.trim().isEmpty || corridor == 'All') {
      return _restaurants;
    }
    return _restaurants.where((r) => r.routeCorridor.toLowerCase() == corridor.toLowerCase()).toList();
  }

  /// Match real restaurants for a specific passenger ride (origin -> destination)
  static List<HighwayRestaurantModel> getRestaurantsForRide(String origin, String destination) {
    final orig = origin.trim().toLowerCase();
    final dest = destination.trim().toLowerCase();
    final routePair = '$orig $dest';

    // Mumbai - Pune corridor
    if ((orig.contains('mumbai') && dest.contains('pune')) ||
        (orig.contains('pune') && dest.contains('mumbai')) ||
        routePair.contains('dadar') && routePair.contains('wakad') ||
        routePair.contains('vashi') && routePair.contains('hinjewadi') ||
        routePair.contains('lonavala') ||
        routePair.contains('khandala')) {
      return _restaurants.where((r) =>
        r.routeCorridor.contains('Mumbai ⇄ Pune') ||
        r.routeCorridor.contains('Old Mumbai ⇄ Pune') ||
        r.city == 'Panvel' || r.city == 'Khalapur' || r.city == 'Lonavala' || r.city == 'Talegaon'
      ).toList();
    }

    // Mumbai - Gujarat / Palghar / Dahanu / Vasai-Virar / Thane
    if (routePair.contains('palghar') || routePair.contains('dahanu') ||
        routePair.contains('vasai') || routePair.contains('virar') ||
        routePair.contains('manor') || routePair.contains('boisar') ||
        routePair.contains('bordi') || routePair.contains('surat') ||
        routePair.contains('gujarat')) {
      return _restaurants.where((r) => r.routeCorridor.contains('Palghar / Dahanu')).toList();
    }

    // Pune - Nashik corridor
    if ((orig.contains('pune') && dest.contains('nashik')) ||
        (orig.contains('nashik') && dest.contains('pune')) ||
        routePair.contains('sangamner') || routePair.contains('alephata') || routePair.contains('manchar')) {
      return _restaurants.where((r) => r.routeCorridor.contains('Pune ⇄ Nashik')).toList();
    }

    // Mumbai - Nashik corridor
    if ((orig.contains('mumbai') && dest.contains('nashik')) ||
        (orig.contains('nashik') && dest.contains('mumbai')) ||
        (orig.contains('thane') && dest.contains('nashik')) ||
        routePair.contains('igatpuri') || routePair.contains('kasara')) {
      return _restaurants.where((r) => r.routeCorridor.contains('Mumbai ⇄ Nashik')).toList();
    }

    // Nashik - Dhule - Jalgaon - Nandurbar (Khandesh)
    if (routePair.contains('dhule') || routePair.contains('jalgaon') ||
        routePair.contains('bhusawal') || routePair.contains('nandurbar') ||
        routePair.contains('malegaon') || routePair.contains('shirpur')) {
      return _restaurants.where((r) => r.routeCorridor.contains('Khandesh')).toList();
    }

    // Mumbai - Goa & Konkan Coastal corridor
    if ((orig.contains('mumbai') && dest.contains('goa')) ||
        (orig.contains('goa') && dest.contains('mumbai')) ||
        routePair.contains('chiplun') || routePair.contains('ratnagiri') ||
        routePair.contains('malvan') || routePair.contains('tarkarli') ||
        routePair.contains('ganpatipule') || routePair.contains('dapoli')) {
      return _restaurants.where((r) =>
        r.routeCorridor.contains('Mumbai ⇄ Goa') ||
        r.routeCorridor.contains('Konkan Coast')
      ).toList();
    }

    // Pune - Kolhapur / Belagavi corridor
    if ((orig.contains('pune') && dest.contains('kolhapur')) ||
        (orig.contains('kolhapur') && dest.contains('pune')) ||
        (orig.contains('pune') && dest.contains('satara')) ||
        routePair.contains('kolhapur') || routePair.contains('karad') ||
        routePair.contains('belagavi') || routePair.contains('belgaum')) {
      return _restaurants.where((r) =>
        r.routeCorridor.contains('Pune ⇄ Kolhapur') ||
        r.routeCorridor.contains('Satara ⇄ Sangli')
      ).toList();
    }

    // Satara - Sangli - Miraj - Pandharpur - Baramati
    if (routePair.contains('sangli') || routePair.contains('miraj') ||
        routePair.contains('pandharpur') || routePair.contains('baramati') ||
        routePair.contains('satara')) {
      return _restaurants.where((r) => r.routeCorridor.contains('Satara ⇄ Sangli')).toList();
    }

    // Mumbai - Alibaug coastal
    if (routePair.contains('alibaug') || routePair.contains('mandwa') || routePair.contains('murud') || routePair.contains('kashid')) {
      return _restaurants.where((r) =>
        r.routeCorridor.contains('Mumbai ⇄ Alibaug') ||
        r.routeCorridor.contains('Konkan Coast')
      ).toList();
    }

    // Pune - Mahabaleshwar / Panchgani
    if (routePair.contains('mahabaleshwar') || routePair.contains('panchgani') || routePair.contains('wai')) {
      return _restaurants.where((r) => r.routeCorridor.contains('Mahabaleshwar')).toList();
    }

    // Pune - Latur / Barshi / Dharashiv
    if (routePair.contains('latur') || routePair.contains('barshi') ||
        routePair.contains('dharashiv') || routePair.contains('osmanabad') ||
        routePair.contains('tuljapur')) {
      return _restaurants.where((r) =>
        r.routeCorridor.contains('Pune ⇄ Latur') ||
        r.routeCorridor.contains('Pune ⇄ Solapur')
      ).toList();
    }

    // Pune - Solapur
    if (routePair.contains('solapur') || routePair.contains('bhigwan') || routePair.contains('indapur')) {
      return _restaurants.where((r) => r.routeCorridor.contains('Pune ⇄ Solapur')).toList();
    }

    // Mumbai / Pune - Shirdi / Ahmednagar
    if (routePair.contains('shirdi') || routePair.contains('ahmednagar') || routePair.contains('shani shingnapur')) {
      return _restaurants.where((r) => r.routeCorridor.contains('Shirdi')).toList();
    }

    // Aurangabad / Sambhajinagar - Nanded - Beed - Jalna
    if (routePair.contains('nanded') || routePair.contains('beed') ||
        routePair.contains('parbhani') || routePair.contains('jalna') ||
        routePair.contains('ellora') || routePair.contains('ajanta')) {
      return _restaurants.where((r) => r.routeCorridor.contains('Marathwada')).toList();
    }

    // Nagpur - Vidarbha (Amravati, Akola, Wardha, Chandrapur, Shegaon)
    if (routePair.contains('amravati') || routePair.contains('akola') ||
        routePair.contains('wardha') || routePair.contains('chandrapur') ||
        routePair.contains('yavatmal') || routePair.contains('gondia') ||
        routePair.contains('shegaon')) {
      return _restaurants.where((r) =>
        r.routeCorridor.contains('Vidarbha') ||
        r.routeCorridor.contains('Samruddhi')
      ).toList();
    }

    // Samruddhi Mahamarg (Mumbai - Nagpur - Sambhajinagar)
    if (routePair.contains('nagpur') || routePair.contains('aurangabad') || routePair.contains('sambhajinagar')) {
      return _restaurants.where((r) =>
        r.routeCorridor.contains('Samruddhi') ||
        r.routeCorridor.contains('Vidarbha') ||
        r.routeCorridor.contains('Marathwada')
      ).toList();
    }

    // Fallback: match city names in origin or destination
    final cityMatches = _restaurants.where((r) =>
      orig.contains(r.city.toLowerCase()) ||
      dest.contains(r.city.toLowerCase()) ||
      (r.city.toLowerCase().contains(orig) && orig.isNotEmpty) ||
      (r.city.toLowerCase().contains(dest) && dest.isNotEmpty)
    ).toList();

    if (cityMatches.isNotEmpty) return cityMatches;

    // Return top 25 highway eateries as general discovery
    return _restaurants.take(25).toList();
  }

  /// Search and filter restaurants
  static List<HighwayRestaurantModel> search({
    String query = '',
    String? corridor,
    bool pureVegOnly = false,
    bool evChargingOnly = false,
    bool open24HoursOnly = false,
    bool minRating45 = false,
  }) {
    final q = query.trim().toLowerCase();

    return _restaurants.where((r) {
      if (corridor != null && corridor.isNotEmpty && corridor != 'All') {
        if (r.routeCorridor.toLowerCase() != corridor.toLowerCase()) {
          return false;
        }
      }

      if (pureVegOnly && !r.isPureVeg) return false;
      if (evChargingOnly && !r.hasEvCharging) return false;
      if (open24HoursOnly && !r.isOpen24Hours) return false;
      if (minRating45 && r.rating < 4.5) return false;

      if (q.isNotEmpty) {
        final matchesName = r.name.toLowerCase().contains(q);
        final matchesCuisine = r.cuisine.toLowerCase().contains(q);
        final matchesCity = r.city.toLowerCase().contains(q);
        final matchesLocation = r.location.toLowerCase().contains(q);
        final matchesHighway = r.highwayName.toLowerCase().contains(q);
        final matchesCorridor = r.routeCorridor.toLowerCase().contains(q);
        final matchesDish = r.specialties.any((dish) => dish.toLowerCase().contains(q));

        if (!matchesName &&
            !matchesCuisine &&
            !matchesCity &&
            !matchesLocation &&
            !matchesHighway &&
            !matchesCorridor &&
            !matchesDish) {
          return false;
        }
      }

      return true;
    }).toList();
  }
}
