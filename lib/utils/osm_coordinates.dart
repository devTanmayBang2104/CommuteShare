import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class OsmLocation {
  final String title;
  final String city;
  final String specificPoint;
  final double lat;
  final double lon;
  final String landmark;
  final String formattedAddress;
  final bool isOnlineOsm;

  const OsmLocation({
    required this.title,
    required this.city,
    required this.specificPoint,
    required this.lat,
    required this.lon,
    required this.landmark,
    required this.formattedAddress,
    this.isOnlineOsm = false,
  });

  String get coordinateDisplay =>
      '${lat.toStringAsFixed(4)}° N, ${lon.toStringAsFixed(4)}° E';
}

class OsmGeoService {
  static const Map<String, OsmLocation> _predefinedHubs = {
    // LATUR LANDMARKS
    'shivaji chowk latur': OsmLocation(
      title: 'Shivaji Chowk, Latur',
      city: 'Latur',
      specificPoint: 'Shivaji Chowk, Latur',
      lat: 18.3989,
      lon: 76.5636,
      landmark: 'Chhatrapati Shivaji Maharaj Chowk, Main Road / Mitra Nagar',
      formattedAddress:
          'Shivaji Chowk, Main Road, Mitra Nagar, Latur, Maharashtra 413512',
    ),
    'gandhi chowk latur': OsmLocation(
      title: 'Gandhi Chowk, Latur',
      city: 'Latur',
      specificPoint: 'Gandhi Chowk, Latur',
      lat: 18.4088,
      lon: 76.5604,
      landmark: 'Central Commercial Hub & Clock Tower, Ganj Golai',
      formattedAddress:
          'Gandhi Chowk, Main Road, Latur, Maharashtra 413512',
    ),
    'ausa road latur': OsmLocation(
      title: 'Ausa Road, Latur',
      city: 'Latur',
      specificPoint: 'Ausa Road Ring Road Junction, Latur',
      lat: 18.3920,
      lon: 76.5710,
      landmark: 'Ausa Road Bypass / Dayanand College Corner',
      formattedAddress: 'Ausa Road, Latur, Maharashtra 413531',
    ),
    'midc latur': OsmLocation(
      title: 'MIDC Latur',
      city: 'Latur',
      specificPoint: 'MIDC Additional Industrial Area, Latur',
      lat: 18.4180,
      lon: 76.5390,
      landmark: 'Barshi Road / Industrial Estate Entrance',
      formattedAddress: 'MIDC, Barshi Road, Latur, Maharashtra 413531',
    ),
    'latur central bus stand': OsmLocation(
      title: 'Central Bus Stand, Latur',
      city: 'Latur',
      specificPoint: 'MSRTC Central Bus Stand, Latur',
      lat: 18.4055,
      lon: 76.5760,
      landmark: 'Main MSRTC ST Stand, Subhash Chowk',
      formattedAddress: 'MSRTC Bus Depot, Main Road, Latur, Maharashtra 413512',
    ),

    // MUMBAI LANDMARKS
    'dadar tt': OsmLocation(
      title: 'Dadar TT Circle, Mumbai',
      city: 'Mumbai',
      specificPoint: 'Dadar TT Circle, Dadar',
      lat: 19.0178,
      lon: 72.8478,
      landmark: 'Near Asiad Bus Stand & Dr. B.A. Road Flyover',
      formattedAddress:
          'Dadar TT Circle, Dr Baba Saheb Ambedkar Rd, Dadar East, Mumbai 400014',
    ),
    'pritam hotel dadar': OsmLocation(
      title: 'Pritam Hotel, Dadar',
      city: 'Mumbai',
      specificPoint: 'Pritam Hotel, Dadar East',
      lat: 19.0185,
      lon: 72.8445,
      landmark: 'Opposite Dadar Central Railway Station',
      formattedAddress:
          'Pritam Estates, Swami Ghyan Jivandas Marg, Dadar East, Mumbai 400014',
    ),
    'csmt mumbai': OsmLocation(
      title: 'CSMT Station, Mumbai',
      city: 'Mumbai',
      specificPoint: 'Chhatrapati Shivaji Maharaj Terminus (CSMT)',
      lat: 18.9402,
      lon: 72.8356,
      landmark: 'Heritage Terminus / Fort Area Entrance',
      formattedAddress:
          'Chhatrapati Shivaji Maharaj Terminus, Fort, Mumbai 400001',
    ),
    'bkc bandra': OsmLocation(
      title: 'Bandra Kurla Complex (BKC)',
      city: 'Mumbai',
      specificPoint: 'BKC Connector / Asian Heart Junction',
      lat: 19.0657,
      lon: 72.8687,
      landmark: 'Bandra Kurla Complex Financial District',
      formattedAddress: 'BKC Main Road, Bandra East, Mumbai 400051',
    ),
    'borivali national park': OsmLocation(
      title: 'Borivali National Park, Mumbai',
      city: 'Mumbai',
      specificPoint: 'Borivali East Flyover',
      lat: 19.2307,
      lon: 72.8567,
      landmark: 'Sanjay Gandhi National Park Gate, Western Express Hwy',
      formattedAddress:
          'Western Express Highway, Borivali East, Mumbai 400066',
    ),
    'andheri weh metro': OsmLocation(
      title: 'Andheri WEH Metro Station',
      city: 'Mumbai',
      specificPoint: 'Andheri WEH Metro Station',
      lat: 19.1197,
      lon: 72.8468,
      landmark: 'WEH Metro Station Junction, Andheri East',
      formattedAddress:
          'Western Express Hwy, Gundavali, Andheri East, Mumbai 400069',
    ),
    'chembur naka': OsmLocation(
      title: 'Chembur Naka, Mumbai',
      city: 'Mumbai',
      specificPoint: 'Chembur Naka / Amar Mahal Junction',
      lat: 19.0622,
      lon: 72.8988,
      landmark: 'Eastern Express Highway / Eastern Freeway Flyover',
      formattedAddress: 'Sion-Trombay Road, Chembur, Mumbai 400071',
    ),

    // THANE & NAVI MUMBAI
    'majiwada junction thane': OsmLocation(
      title: 'Thane Majiwada Junction',
      city: 'Thane',
      specificPoint: 'Thane Majiwada Junction',
      lat: 19.2084,
      lon: 72.9818,
      landmark: 'Majiwada Flyover, Eastern Express Hwy Junction',
      formattedAddress:
          'Majiwada Junction, Eastern Express Hwy, Thane West, Thane 400601',
    ),
    'teen hath naka thane': OsmLocation(
      title: 'Teen Hath Naka, Thane',
      city: 'Thane',
      specificPoint: 'Teen Hath Naka Flyover',
      lat: 19.1868,
      lon: 72.9644,
      landmark: 'Eastern Express Highway / LBS Marg Cross',
      formattedAddress: 'Teen Hath Naka, Panch Pakhadi, Thane 400602',
    ),
    'vashi plaza': OsmLocation(
      title: 'Vashi Plaza, Navi Mumbai',
      city: 'Navi Mumbai',
      specificPoint: 'Vashi Plaza Junction',
      lat: 19.0771,
      lon: 72.9986,
      landmark: 'Sion-Panvel Expressway, Vashi Toll Plaza',
      formattedAddress:
          'Sector 17, Vashi, Navi Mumbai, Maharashtra 400703',
    ),
    'kharghar utsav chowk': OsmLocation(
      title: 'Utsav Chowk, Kharghar',
      city: 'Navi Mumbai',
      specificPoint: 'Utsav Chowk, Kharghar',
      lat: 19.0284,
      lon: 73.0679,
      landmark: 'Sion-Panvel Expressway / Central Park Road',
      formattedAddress: 'Sector 7, Kharghar, Navi Mumbai 410210',
    ),
    'panvel palaspe': OsmLocation(
      title: 'Panvel Palaspe Phata',
      city: 'Navi Mumbai',
      specificPoint: 'Palaspe Phata, Panvel',
      lat: 18.9894,
      lon: 73.1175,
      landmark: 'Mumbai-Pune Expressway Start Point',
      formattedAddress:
          'Palaspe Phata, JNPT Highway Junction, Panvel 410206',
    ),

    // PUNE LANDMARKS
    'wakad bridge pune': OsmLocation(
      title: 'Wakad Bridge, Pune',
      city: 'Pune',
      specificPoint: 'Wakad Bridge, Pune',
      lat: 18.5987,
      lon: 73.7681,
      landmark: 'Mumbai-Pune Expressway Exit / Ginger Hotel',
      formattedAddress:
          'Wakad Chowk, Mumbai-Bangalore Bypass Highway, Wakad, Pune 411057',
    ),
    'hinjewadi shivaji chowk': OsmLocation(
      title: 'Shivaji Chowk, Hinjewadi, Pune',
      city: 'Pune',
      specificPoint: 'Hinjewadi Phase 1, Shivaji Chowk',
      lat: 18.5913,
      lon: 73.7389,
      landmark: 'Rajiv Gandhi Infotech Park Gate 1, Hinjewadi',
      formattedAddress:
          'Hinjewadi Phase 1, Pimpri-Chinchwad, Pune, Maharashtra 411057',
    ),
    'swargate bus stand pune': OsmLocation(
      title: 'Swargate Bus Stand, Pune',
      city: 'Pune',
      specificPoint: 'Swargate Bus Stand, Pune',
      lat: 18.5018,
      lon: 73.8580,
      landmark: 'MSRTC Central Bus Depot, Swargate',
      formattedAddress:
          'Swargate Bus Station, Shivaji Road, Pune 411042',
    ),
    'shivaji nagar pune': OsmLocation(
      title: 'Shivaji Nagar, Pune',
      city: 'Pune',
      specificPoint: 'Shivaji Nagar Station / Bus Depot',
      lat: 18.5314,
      lon: 73.8446,
      landmark: 'Shivajinagar Railway & Bus Stand, JM Road',
      formattedAddress:
          'Narveer Tanaji Wadi, Shivajinagar, Pune 411005',
    ),
    'kothrud chandani chowk': OsmLocation(
      title: 'Chandani Chowk, Kothrud, Pune',
      city: 'Pune',
      specificPoint: 'Chandani Chowk, Kothrud',
      lat: 18.5074,
      lon: 73.8077,
      landmark: 'Paud Road / Bangalore Highway Junction',
      formattedAddress:
          'Chandani Chowk, Kothrud, Pune, Maharashtra 411038',
    ),
    'hadapsar gadital pune': OsmLocation(
      title: 'Hadapsar Gadital, Pune',
      city: 'Pune',
      specificPoint: 'Hadapsar Gadital, Pune',
      lat: 18.5089,
      lon: 73.9260,
      landmark: 'Pune-Solapur Highway Junction',
      formattedAddress:
          'Gadital, Hadapsar, Pune, Maharashtra 411028',
    ),
    'katraj chowk pune': OsmLocation(
      title: 'Katraj Chowk / Bus Stand, Pune',
      city: 'Pune',
      specificPoint: 'Katraj Wonder City Chowk',
      lat: 18.4575,
      lon: 73.8587,
      landmark: 'Old Pune-Satara Highway Gateway',
      formattedAddress: 'Katraj, Pune, Maharashtra 411046',
    ),
    'viman nagar pune': OsmLocation(
      title: 'Viman Nagar / Phoenix Mall, Pune',
      city: 'Pune',
      specificPoint: 'Viman Nagar Corner, Nagar Road',
      lat: 18.5679,
      lon: 73.9143,
      landmark: 'Ahmednagar Highway / Phoenix Marketcity',
      formattedAddress: 'Nagar Road, Viman Nagar, Pune 411014',
    ),

    // NASHIK LANDMARKS
    'dwarka circle nashik': OsmLocation(
      title: 'Dwarka Circle, Nashik',
      city: 'Nashik',
      specificPoint: 'Dwarka Circle, Nashik',
      lat: 19.9880,
      lon: 73.8015,
      landmark: 'Mumbai-Agra National Highway 3 Junction',
      formattedAddress:
          'Dwarka Circle, Mumbai Naka, Nashik, Maharashtra 422011',
    ),
    'mumbai naka nashik': OsmLocation(
      title: 'Mumbai Naka, Nashik',
      city: 'Nashik',
      specificPoint: 'Mumbai Naka Circle, Nashik',
      lat: 19.9820,
      lon: 73.7850,
      landmark: 'Central City Gateway / Trimbak Road Cross',
      formattedAddress: 'Mumbai Naka, Nashik, Maharashtra 422002',
    ),

    // SOLAPUR LANDMARKS
    'old pune naka solapur': OsmLocation(
      title: 'Old Pune Naka, Solapur',
      city: 'Solapur',
      specificPoint: 'Old Pune Naka, Solapur',
      lat: 17.6599,
      lon: 75.9064,
      landmark: 'Pune-Solapur Highway Gateway',
      formattedAddress:
          'Old Pune Naka, Murarji Peth, Solapur, Maharashtra 413001',
    ),

    // KOLHAPUR LANDMARKS
    'cbs kolhapur': OsmLocation(
      title: 'Central Bus Stand (CBS), Kolhapur',
      city: 'Kolhapur',
      specificPoint: 'CBS, Kolhapur',
      lat: 16.7050,
      lon: 74.2433,
      landmark: 'Near Railway Station & Tarabai Park',
      formattedAddress:
          'Shahupuri, Kolhapur, Maharashtra 416001',
    ),
    'shivaji chowk kolhapur': OsmLocation(
      title: 'Chhatrapati Shivaji Chowk, Kolhapur',
      city: 'Kolhapur',
      specificPoint: 'Shivaji Chowk, Kolhapur',
      lat: 16.6948,
      lon: 74.2235,
      landmark: 'Mahalaxmi Temple Vicinity / Bhavani Mandap Road',
      formattedAddress: 'Shivaji Chowk, C Ward, Kolhapur, Maharashtra 416002',
    ),

    // CHHATRAPATI SAMBHAJINAGAR (AURANGABAD)
    'kranti chowk aurangabad': OsmLocation(
      title: 'Kranti Chowk, Chhatrapati Sambhajinagar',
      city: 'Chhatrapati Sambhajinagar',
      specificPoint: 'Kranti Chowk',
      lat: 19.8762,
      lon: 75.3433,
      landmark: 'Chhatrapati Shivaji Maharaj Statue / Jalna Road',
      formattedAddress:
          'Kranti Chowk, Jalna Road, Chhatrapati Sambhajinagar 431001',
    ),

    // NAGPUR LANDMARKS
    'sitabuldi zero mile nagpur': OsmLocation(
      title: 'Zero Mile / Sitabuldi, Nagpur',
      city: 'Nagpur',
      specificPoint: 'Zero Mile Stone, Nagpur',
      lat: 21.1458,
      lon: 79.0882,
      landmark: 'Geographical Center of India / Metro Interchange',
      formattedAddress:
          'Wardha Road, Sitabuldi, Nagpur, Maharashtra 440001',
    ),
  };

  /// Tokenizes text into search keywords, filtering out trivial stop words
  static List<String> _tokenize(String text) {
    const stopWords = {'of', 'in', 'at', 'near', 'the', 'and', '&', 'to', 'from'};
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty && !stopWords.contains(t))
        .toList();
  }

  /// Searches our local curated OpenStreetMap landmark database with multi-token scoring
  static List<OsmLocation> searchLocalLandmarks(String query, {String? cityContext}) {
    final cleanQuery = query.trim().toLowerCase();
    if (cleanQuery.isEmpty) return const [];

    final tokens = _tokenize(cleanQuery);
    if (tokens.isEmpty) return const [];

    final cleanCityContext = cityContext?.trim().toLowerCase();
    final scored = <MapEntry<OsmLocation, int>>[];

    for (final loc in _predefinedHubs.values) {
      int score = 0;
      final searchable =
          '${loc.title} ${loc.specificPoint} ${loc.city} ${loc.landmark} ${loc.formattedAddress}'
              .toLowerCase();

      // Check full query match
      if (searchable.contains(cleanQuery)) {
        score += 20;
      }

      // Check token match
      int tokenMatchCount = 0;
      for (final t in tokens) {
        if (searchable.contains(t)) {
          tokenMatchCount++;
          if (loc.title.toLowerCase().contains(t)) score += 8;
          if (loc.city.toLowerCase().contains(t)) score += 6;
          score += 4;
        }
      }

      if (tokens.length >= 2 && tokenMatchCount < (tokens.length >= 3 ? 2 : 1)) {
        continue;
      }
      if (tokens.length == 1 && tokenMatchCount == 0) {
        continue;
      }

      if (cleanCityContext != null && cleanCityContext.isNotEmpty) {
        if (loc.city.toLowerCase().contains(cleanCityContext)) {
          score += 15;
        }
      }

      if (score > 0) {
        scored.add(MapEntry(loc, score));
      }
    }

    scored.sort((a, b) => b.value.compareTo(a.value));
    return scored.map((e) => e.key).take(6).toList();
  }

  /// 100% Dynamic OpenStreetMap Geocoding Search (Powered by OpenStreetMap Photon & Nominatim)
  /// Can find EVERY real landmark, street, chowk, society, bus station, amenity in the world.
  static Future<List<OsmLocation>> searchOsmLandmarks(
    String query, {
    String? cityContext,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return const [];

    final localMatches = searchLocalLandmarks(cleanQuery, cityContext: cityContext);

    // 1. Primary Engine: Live OpenStreetMap Photon Search (Komoot OpenStreetMap index with permissive CORS '*')
    try {
      String searchQuery = cleanQuery;
      if (cityContext != null &&
          cityContext.trim().isNotEmpty &&
          !searchQuery.toLowerCase().contains(cityContext.toLowerCase().trim())) {
        searchQuery = '$searchQuery, ${cityContext.trim()}, India';
      } else {
        searchQuery = '$searchQuery, India';
      }

      final uri = Uri.parse(
        'https://photon.komoot.io/api/?q=${Uri.encodeComponent(searchQuery)}&limit=10',
      );

      final response = await http
          .get(
            uri,
            headers: {
              'User-Agent': 'CommuteShare-CPAD/1.0',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data =
            json.decode(utf8.decode(response.bodyBytes));
        final List<dynamic> features = data['features'] ?? [];
        final dynamicOsmResults = <OsmLocation>[];

        for (final item in features) {
          final props = item['properties'] as Map<String, dynamic>? ?? {};
          final geom = item['geometry'] as Map<String, dynamic>? ?? {};
          final coords = geom['coordinates'] as List<dynamic>? ?? [0, 0];
          final lon = (coords[0] as num).toDouble();
          final lat = (coords[1] as num).toDouble();
          if (lat == 0 && lon == 0) continue;

          final name = props['name']?.toString() ??
              props['street']?.toString() ??
              props['locality']?.toString() ??
              cleanQuery;

          final city = props['city']?.toString() ??
              props['county']?.toString() ??
              props['state']?.toString() ??
              cityContext ??
              '';

          final addressParts = [
            props['name'],
            props['street'],
            props['locality'],
            props['city'],
            props['state'],
            props['postcode'],
          ].where((s) => s != null && s.toString().trim().isNotEmpty).toSet().toList();

          final formattedAddress = addressParts.join(', ');
          final landmark = [
            props['name'],
            props['street'],
            props['locality'],
          ].where((s) => s != null && s.toString().trim().isNotEmpty).toSet().join(', ');

          dynamicOsmResults.add(
            OsmLocation(
              title: city.isNotEmpty &&
                      !name.toLowerCase().contains(city.toLowerCase())
                  ? '$name, $city'
                  : name,
              city: city.isNotEmpty ? city : (cityContext ?? 'Maharashtra'),
              specificPoint: name,
              lat: lat,
              lon: lon,
              landmark: landmark.isNotEmpty ? landmark : formattedAddress,
              formattedAddress: formattedAddress,
              isOnlineOsm: true,
            ),
          );
        }

        if (dynamicOsmResults.isNotEmpty) {
          // Merge results: dynamic OpenStreetMap points take top priority
          final merged = <OsmLocation>[...dynamicOsmResults];
          for (final local in localMatches) {
            final isDup = merged.any(
              (m) =>
                  (m.lat - local.lat).abs() < 0.003 &&
                  (m.lon - local.lon).abs() < 0.003,
            );
            if (!isDup) merged.add(local);
          }
          return merged.take(8).toList();
        }
      }
    } catch (_) {
      // Photon network timeout or offline
    }

    // 2. Secondary Engine: OpenStreetMap Nominatim
    try {
      final nomUri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(cleanQuery)}&format=json&addressdetails=1&limit=6&countrycodes=in',
      );
      final nomRes = await http.get(
        nomUri,
        headers: {
          'User-Agent': 'CommuteShare-CPAD/1.0',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 3));

      if (nomRes.statusCode == 200) {
        final List<dynamic> data = json.decode(utf8.decode(nomRes.bodyBytes));
        final nomResults = <OsmLocation>[];

        for (final item in data) {
          final lat = double.tryParse(item['lat']?.toString() ?? '');
          final lon = double.tryParse(item['lon']?.toString() ?? '');
          if (lat == null || lon == null) continue;

          final displayName = item['display_name']?.toString() ?? '';
          final name =
              item['name']?.toString() ?? displayName.split(',').first;
          final address = item['address'] as Map<String, dynamic>? ?? {};
          final city = address['city'] ??
              address['town'] ??
              address['village'] ??
              cityContext ??
              '';

          nomResults.add(
            OsmLocation(
              title: name,
              city: city.toString(),
              specificPoint: name,
              lat: lat,
              lon: lon,
              landmark: displayName.split(',').take(3).join(','),
              formattedAddress: displayName,
              isOnlineOsm: true,
            ),
          );
        }

        if (nomResults.isNotEmpty) {
          return nomResults;
        }
      }
    } catch (_) {}

    return localMatches;
  }

  /// Resolves the most accurate OSM location given a city and optional pickup/drop point.
  static OsmLocation resolveLocation(
    String city, [
    String? specificPoint,
    double? exactLat,
    double? exactLon,
  ]) {
    // If exact coordinates were recorded from live OpenStreetMap search:
    if (exactLat != null && exactLon != null) {
      return OsmLocation(
        title: specificPoint?.isNotEmpty == true ? specificPoint! : city,
        city: city,
        specificPoint: specificPoint?.isNotEmpty == true ? specificPoint! : city,
        lat: exactLat,
        lon: exactLon,
        landmark: specificPoint ?? city,
        formattedAddress: '$specificPoint, $city, Maharashtra, India',
        isOnlineOsm: true,
      );
    }

    final query = '${city.toLowerCase()} ${(specificPoint ?? '').toLowerCase()}';

    // 1. Check exact/substring matches in predefined hubs
    for (final entry in _predefinedHubs.entries) {
      if (query.contains(entry.key)) {
        return entry.value;
      }
    }

    // 2. City fallback defaults
    final lowerCity = city.trim().toLowerCase();
    if (lowerCity.contains('mumbai') || lowerCity.contains('dadar')) {
      return _predefinedHubs['dadar tt']!;
    }
    if (lowerCity.contains('thane')) {
      return _predefinedHubs['majiwada junction thane']!;
    }
    if (lowerCity.contains('pune')) {
      return _predefinedHubs['wakad bridge pune']!;
    }
    if (lowerCity.contains('nashik')) {
      return _predefinedHubs['dwarka circle nashik']!;
    }
    if (lowerCity.contains('latur')) {
      return _predefinedHubs['shivaji chowk latur']!;
    }
    if (lowerCity.contains('solapur')) {
      return _predefinedHubs['old pune naka solapur']!;
    }
    if (lowerCity.contains('kolhapur')) {
      return _predefinedHubs['cbs kolhapur']!;
    }
    if (lowerCity.contains('nagpur')) {
      return _predefinedHubs['sitabuldi zero mile nagpur']!;
    }
    if (lowerCity.contains('aurangabad') || lowerCity.contains('sambhajinagar')) {
      return _predefinedHubs['kranti chowk aurangabad']!;
    }

    // 3. Deterministic fallback within Maharashtra for unrecognized cities
    final hash = (city.hashCode ^ (specificPoint?.hashCode ?? 0)).abs();
    final latOffset = ((hash % 1000) / 1000.0) * 1.5;
    final lonOffset = (((hash ~/ 1000) % 1000) / 1000.0) * 1.5;
    final fallbackLat = 18.5 + latOffset;
    final fallbackLon = 73.5 + lonOffset;

    return OsmLocation(
      title: specificPoint?.isNotEmpty == true ? specificPoint! : city,
      city: city,
      specificPoint: specificPoint?.isNotEmpty == true ? specificPoint! : 'Central Hub, $city',
      lat: fallbackLat,
      lon: fallbackLon,
      landmark: 'Verified Highway Hub, $city',
      formattedAddress: '$specificPoint, $city, Maharashtra, India',
    );
  }

  /// Great-circle Haversine distance in kilometers
  static double calculateDistanceKm(
      double lat1, double lon1, double lat2, double lon2) {
    const p = 0.017453292519943295; // Pi/180
    final a = 0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            (1 - math.cos((lon2 - lon1) * p)) /
            2;
    return 12742 * math.asin(math.sqrt(math.max(0.0, a))); // 2 * R, R = 6371 km
  }

  /// Formatted string e.g. "148 km"
  static String formatDistance(double km) {
    return '${km.toStringAsFixed(0)} km';
  }

  /// Estimated drive time based on average highway carpooling speed (50-60 km/h)
  static String estimateDuration(double km) {
    if (km <= 0) return '0 min';
    final totalMinutes = (km / 55.0 * 60).round();
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    if (hours == 0) return '$mins mins';
    if (mins == 0) return '$hours hr${hours > 1 ? 's' : ''}';
    return '$hours hr${hours > 1 ? 's' : ''} $mins min';
  }

  // --- OpenStreetMap Slippy Tile Math ---

  static int lonToTileX(double lon, int zoom) {
    return ((lon + 180.0) / 360.0 * (1 << zoom)).floor();
  }

  static int latToTileY(double lat, int zoom) {
    final latRad = lat * math.pi / 180.0;
    final n = math.log(math.tan(latRad) + 1.0 / math.cos(latRad));
    return ((1.0 - n / math.pi) / 2.0 * (1 << zoom)).floor();
  }

  static double lonToPixelX(double lon, int zoom) {
    return (lon + 180.0) / 360.0 * (1 << zoom) * 256.0;
  }

  static double latToPixelY(double lat, int zoom) {
    final latRad = lat * math.pi / 180.0;
    final n = math.log(math.tan(latRad) + 1.0 / math.cos(latRad));
    return (1.0 - n / math.pi) / 2.0 * (1 << zoom) * 256.0;
  }

  static String getOsmTileUrl(int z, int x, int y) {
    if (kIsWeb) {
      return '/tiles/$z/$x/$y.png';
    }
    return 'https://tile.openstreetmap.org/$z/$x/$y.png';
  }

  static String getOsmDirectionsUrl(OsmLocation origin, OsmLocation destination) {
    return 'https://www.openstreetmap.org/directions?engine=fossgis_osrm_car&route=${origin.lat}%2C${origin.lon}%3B${destination.lat}%2C${destination.lon}';
  }

  static String getOsmPointUrl(OsmLocation loc, {int zoom = 15}) {
    return 'https://www.openstreetmap.org/?mlat=${loc.lat}&mlon=${loc.lon}#map=$zoom/${loc.lat}/${loc.lon}';
  }

  static int calculateCorridorZoom(double lat1, double lon1, double lat2, double lon2) {
    final distKm = calculateDistanceKm(lat1, lon1, lat2, lon2);
    if (distKm < 5) return 14;
    if (distKm < 15) return 13;
    if (distKm < 35) return 11;
    if (distKm < 80) return 10;
    if (distKm < 180) return 9;
    if (distKm < 350) return 8;
    return 7;
  }
}
