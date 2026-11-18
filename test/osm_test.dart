import 'package:flutter_test/flutter_test.dart';
import 'package:commute_share/utils/osm_coordinates.dart';

void main() {
  group('OpenStreetMap Coordinates & Dynamic Geocoding Tests', () {
    test('Resolves Dadar TT Circle for Mumbai pickup point correctly', () {
      final loc = OsmGeoService.resolveLocation('Mumbai', 'Dadar TT Circle, Dadar');
      expect(loc.city, equals('Mumbai'));
      expect(loc.lat, closeTo(19.0178, 0.001));
      expect(loc.lon, closeTo(72.8478, 0.001));
      expect(loc.landmark, contains('Asiad Bus Stand'));
    });

    test('Resolves Wakad Bridge for Pune drop point correctly', () {
      final loc = OsmGeoService.resolveLocation('Pune', 'Wakad Bridge, Pune');
      expect(loc.city, equals('Pune'));
      expect(loc.lat, closeTo(18.5987, 0.001));
      expect(loc.lon, closeTo(73.7681, 0.001));
      expect(loc.landmark, contains('Mumbai-Pune Expressway'));
    });

    test('Calculates Mumbai to Pune distance (~120-150 km) accurately', () {
      final dadar = OsmGeoService.resolveLocation('Mumbai', 'Dadar TT Circle');
      final wakad = OsmGeoService.resolveLocation('Pune', 'Wakad Bridge');
      final distance = OsmGeoService.calculateDistanceKm(
        dadar.lat,
        dadar.lon,
        wakad.lat,
        wakad.lon,
      );
      expect(distance, greaterThan(100.0));
      expect(distance, lessThan(160.0));
      expect(OsmGeoService.formatDistance(distance), contains('km'));
      expect(OsmGeoService.estimateDuration(distance), contains('hr'));
    });

    test('Spherical Mercator tile projection produces valid tile indices', () {
      final tileX = OsmGeoService.lonToTileX(72.8478, 10);
      final tileY = OsmGeoService.latToTileY(19.0178, 10);

      expect(tileX, greaterThan(0));
      expect(tileX, lessThan(1024));
      expect(tileY, greaterThan(0));
      expect(tileY, lessThan(1024));

      final tileUrl = OsmGeoService.getOsmTileUrl(10, tileX, tileY);
      expect(tileUrl, equals('https://tile.openstreetmap.org/10/$tileX/$tileY.png'));
    });

    test('OpenStreetMap live directions URL generator formats valid OSRM query', () {
      final origin = OsmGeoService.resolveLocation('Mumbai', 'Dadar TT Circle');
      final dest = OsmGeoService.resolveLocation('Pune', 'Wakad Bridge');
      final url = OsmGeoService.getOsmDirectionsUrl(origin, dest);

      expect(url, contains('https://www.openstreetmap.org/directions'));
      expect(url, contains('fossgis_osrm_car'));
      expect(url, contains('route='));
    });

    test('Deterministic fallback guarantees non-null coordinates for arbitrary cities', () {
      final loc = OsmGeoService.resolveLocation('UnknownTownX');
      expect(loc.lat, greaterThan(15.0));
      expect(loc.lat, lessThan(22.0));
      expect(loc.lon, greaterThan(70.0));
      expect(loc.lon, lessThan(80.0));
    });

    test('Search "shivaji chowk of latur" returns Shivaji Chowk Latur OSM landmark', () {
      final suggestions = OsmGeoService.searchLocalLandmarks('shivaji chowk of latur');
      expect(suggestions.isNotEmpty, isTrue);
      final first = suggestions.first;
      expect(first.title, contains('Shivaji Chowk, Latur'));
      expect(first.city, equals('Latur'));
      expect(first.lat, closeTo(18.3989, 0.005));
      expect(first.lon, closeTo(76.5636, 0.005));
    });

    test('Search "wakad" returns Wakad Bridge Pune OSM landmark', () {
      final suggestions = OsmGeoService.searchLocalLandmarks('wakad');
      expect(suggestions.isNotEmpty, isTrue);
      expect(suggestions.first.title, contains('Wakad Bridge, Pune'));
      expect(suggestions.first.city, equals('Pune'));
    });

    test('Dynamic live search queries OpenStreetMap Photon engine for arbitrary location', () async {
      final results = await OsmGeoService.searchOsmLandmarks('vjti mumbai');
      expect(results.isNotEmpty, isTrue);
      expect(results.first.lat, greaterThan(18.0));
      expect(results.first.lon, greaterThan(72.0));
    });
  });
}
