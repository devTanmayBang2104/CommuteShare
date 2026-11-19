import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/osm_coordinates.dart';
import '../utils/platform_storage.dart';

enum MapDisplayMode {
  corridor,
  pickup,
  drop,
}

class OsmMapWidget extends StatefulWidget {
  final String originCity;
  final String destinationCity;
  final String? pickupPoint;
  final String? dropPoint;
  final double? pickupLat;
  final double? pickupLon;
  final double? dropLat;
  final double? dropLon;
  final double height;
  final bool showCards;
  final bool compact;

  const OsmMapWidget({
    super.key,
    required this.originCity,
    required this.destinationCity,
    this.pickupPoint,
    this.dropPoint,
    this.pickupLat,
    this.pickupLon,
    this.dropLat,
    this.dropLon,
    this.height = 300,
    this.showCards = true,
    this.compact = false,
  });

  @override
  State<OsmMapWidget> createState() => _OsmMapWidgetState();
}

class _OsmMapWidgetState extends State<OsmMapWidget> {
  MapDisplayMode _mode = MapDisplayMode.corridor;

  late OsmLocation _pickupLoc;
  late OsmLocation _dropLoc;
  late double _distanceKm;
  late String _estDuration;

  @override
  void initState() {
    super.initState();
    _resolveLocations();
  }

  @override
  void didUpdateWidget(covariant OsmMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.originCity != widget.originCity ||
        oldWidget.destinationCity != widget.destinationCity ||
        oldWidget.pickupPoint != widget.pickupPoint ||
        oldWidget.dropPoint != widget.dropPoint) {
      _resolveLocations();
    }
  }

  void _resolveLocations() {
    _pickupLoc = OsmGeoService.resolveLocation(
      widget.originCity,
      widget.pickupPoint,
      widget.pickupLat,
      widget.pickupLon,
    );
    _dropLoc = OsmGeoService.resolveLocation(
      widget.destinationCity,
      widget.dropPoint,
      widget.dropLat,
      widget.dropLon,
    );
    _distanceKm = OsmGeoService.calculateDistanceKm(
      _pickupLoc.lat,
      _pickupLoc.lon,
      _dropLoc.lat,
      _dropLoc.lon,
    );
    _estDuration = OsmGeoService.estimateDuration(_distanceKm);
  }

  void _openOsmDirections() {
    final url = OsmGeoService.getOsmDirectionsUrl(_pickupLoc, _dropLoc);
    PlatformStorage.openUrl(url);
  }

  void _openOsmPoint(OsmLocation loc) {
    final url = OsmGeoService.getOsmPointUrl(loc);
    PlatformStorage.openUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: AppTheme.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Bar
          _buildHeaderBar(),

          // Interactive Map Viewport with real OSM Tiles
          _buildMapViewport(),

          // Mode Selector Pills
          _buildModeSelector(),

          // Location Detail Cards (Pickup & Drop)
          if (widget.showCards) ...[
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            _buildLocationCards(),
          ],
        ],
      ),
    );
  }

  Widget _buildHeaderBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF0D9488).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.map_rounded,
              size: 18,
              color: Color(0xFF0D9488),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'OpenStreetMap',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppTheme.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF86EFAC)),
                      ),
                      child: const Text(
                        'LIVE TILES',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF166534),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  '${OsmGeoService.formatDistance(_distanceKm)} corridor • $_estDuration via Highway',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: _openOsmDirections,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFCBD5E1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Text(
                    'Full Map',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.open_in_new_rounded, size: 13, color: AppTheme.primaryDark),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapViewport() {
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;

          // Determine focus point and zoom based on current mode
          double centerLat;
          double centerLon;
          int zoom;

          switch (_mode) {
            case MapDisplayMode.corridor:
              centerLat = (_pickupLoc.lat + _dropLoc.lat) / 2.0;
              centerLon = (_pickupLoc.lon + _dropLoc.lon) / 2.0;
              zoom = OsmGeoService.calculateCorridorZoom(
                _pickupLoc.lat,
                _pickupLoc.lon,
                _dropLoc.lat,
                _dropLoc.lon,
              );
              break;
            case MapDisplayMode.pickup:
              centerLat = _pickupLoc.lat;
              centerLon = _pickupLoc.lon;
              zoom = 14;
              break;
            case MapDisplayMode.drop:
              centerLat = _dropLoc.lat;
              centerLon = _dropLoc.lon;
              zoom = 14;
              break;
          }

          final centerPixX = OsmGeoService.lonToPixelX(centerLon, zoom);
          final centerPixY = OsmGeoService.latToPixelY(centerLat, zoom);

          final minX = centerPixX - width / 2.0;
          final minY = centerPixY - height / 2.0;
          final maxX = centerPixX + width / 2.0;
          final maxY = centerPixY + height / 2.0;

          final startTileX = (minX / 256.0).floor();
          final endTileX = (maxX / 256.0).floor();
          final startTileY = (minY / 256.0).floor();
          final endTileY = (maxY / 256.0).floor();

          // Marker positions in viewport pixels
          final pickupScreenX = OsmGeoService.lonToPixelX(_pickupLoc.lon, zoom) - minX;
          final pickupScreenY = OsmGeoService.latToPixelY(_pickupLoc.lat, zoom) - minY;
          final dropScreenX = OsmGeoService.lonToPixelX(_dropLoc.lon, zoom) - minX;
          final dropScreenY = OsmGeoService.latToPixelY(_dropLoc.lat, zoom) - minY;

          final tiles = <Widget>[];
          final maxTilesPerSide = 1 << zoom;

          for (int tx = startTileX; tx <= endTileX; tx++) {
            for (int ty = startTileY; ty <= endTileY; ty++) {
              if (tx < 0 || tx >= maxTilesPerSide || ty < 0 || ty >= maxTilesPerSide) {
                continue;
              }
              final left = tx * 256.0 - minX;
              final top = ty * 256.0 - minY;
              final url = OsmGeoService.getOsmTileUrl(zoom, tx, ty);

              tiles.add(
                Positioned(
                  left: left,
                  top: top,
                  width: 256,
                  height: 256,
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (ctx, err, stack) => Image.network(
                      'https://tile.openstreetmap.org/$zoom/$tx/$ty.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: const Color(0xFFE2E8F0),
                        child: Center(
                          child: Icon(
                            Icons.map_outlined,
                            color: Colors.grey.shade400,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }
          }

          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // Background tile grid
              Container(color: const Color(0xFFF1F5F9)),
              ...tiles,

              // Route Line Canvas (Corridor mode)
              if (_mode == MapDisplayMode.corridor)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _OsmRoutePainter(
                      start: Offset(pickupScreenX, pickupScreenY),
                      end: Offset(dropScreenX, dropScreenY),
                    ),
                  ),
                ),

              // Pickup Marker (Green Pin A)
              Positioned(
                left: pickupScreenX - 22,
                top: pickupScreenY - 44,
                child: _buildPin(
                  label: 'A',
                  title: _pickupLoc.title,
                  color: const Color(0xFF059669),
                  isPickup: true,
                  isActive: _mode == MapDisplayMode.pickup || _mode == MapDisplayMode.corridor,
                ),
              ),

              // Drop Marker (Red Pin B)
              Positioned(
                left: dropScreenX - 22,
                top: dropScreenY - 44,
                child: _buildPin(
                  label: 'B',
                  title: _dropLoc.title,
                  color: const Color(0xFFDC2626),
                  isPickup: false,
                  isActive: _mode == MapDisplayMode.drop || _mode == MapDisplayMode.corridor,
                ),
              ),

              // Bottom Attribution Bar
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: const Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),

              // Distance & Highway Chip (Bottom Left)
              Positioned(
                left: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.directions_car_filled_rounded,
                        color: Color(0xFF2DD4BF),
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${OsmGeoService.formatDistance(_distanceKm)} • $_estDuration',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPin({
    required String label,
    required String title,
    required Color color,
    required bool isPickup,
    required bool isActive,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Callout Tag
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.4),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            '$label: $title',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 2),
        // Pin Icon with pulsing halo
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              isPickup ? Icons.trip_origin_rounded : Icons.location_on_rounded,
              color: color,
              size: 18,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: const Color(0xFFF8FAFC),
      child: Row(
        children: [
          _buildModePill(
            mode: MapDisplayMode.corridor,
            label: 'Corridor',
            icon: Icons.alt_route_rounded,
          ),
          const SizedBox(width: 8),
          _buildModePill(
            mode: MapDisplayMode.pickup,
            label: 'Pickup (A)',
            icon: Icons.trip_origin_rounded,
            color: const Color(0xFF059669),
          ),
          const SizedBox(width: 8),
          _buildModePill(
            mode: MapDisplayMode.drop,
            label: 'Drop (B)',
            icon: Icons.location_on_rounded,
            color: const Color(0xFFDC2626),
          ),
        ],
      ),
    );
  }

  Widget _buildModePill({
    required MapDisplayMode mode,
    required String label,
    required IconData icon,
    Color? color,
  }) {
    final isSelected = _mode == mode;
    final activeColor = color ?? AppTheme.primary;

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _mode = mode),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? activeColor : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? activeColor : const Color(0xFFE2E8F0),
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    )
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected ? Colors.white : AppTheme.textSecondary,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationCards() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          _buildLocationCard(
            badgeLabel: 'PICKUP POINT (A)',
            badgeColor: const Color(0xFF059669),
            badgeBg: const Color(0xFFECFDF5),
            location: _pickupLoc,
            icon: Icons.trip_origin_rounded,
          ),
          const SizedBox(height: 12),
          _buildLocationCard(
            badgeLabel: 'DROP POINT (B)',
            badgeColor: const Color(0xFFDC2626),
            badgeBg: const Color(0xFFFEF2F2),
            location: _dropLoc,
            icon: Icons.location_on_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard({
    required String badgeLabel,
    required Color badgeColor,
    required Color badgeBg,
    required OsmLocation location,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: badgeBg,
              shape: BoxShape.circle,
              border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
            ),
            child: Icon(icon, size: 18, color: badgeColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badgeLabel,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: badgeColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    Text(
                      location.coordinateDisplay,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  location.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  location.landmark,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF0F766E),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  location.formattedAddress,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => _openOsmPoint(location),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: const Icon(
                Icons.open_in_new_rounded,
                size: 15,
                color: AppTheme.primaryDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OsmRoutePainter extends CustomPainter {
  final Offset start;
  final Offset end;

  _OsmRoutePainter({required this.start, required this.end});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw glowing corridor underlay
    final glowPaint = Paint()
      ..color = const Color(0xFF0D9488).withValues(alpha: 0.35)
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Gentle bezier curve to simulate highway geometry
    final path = Path();
    path.moveTo(start.dx, start.dy);
    final midX = (start.dx + end.dx) / 2.0;
    final midY = (start.dy + end.dy) / 2.0;
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    // Perpendicular bow
    final controlPoint = Offset(midX - dy * 0.15, midY + dx * 0.15);
    path.quadraticBezierTo(controlPoint.dx, controlPoint.dy, end.dx, end.dy);

    canvas.drawPath(path, glowPaint);

    // 2. Draw solid primary route line
    final routePaint = Paint()
      ..color = const Color(0xFF0F766E)
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(path, routePaint);

    // 3. Draw dashed white center line
    final dashPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    _drawDashedPath(canvas, path, dashPaint, dashLength: 6, dashSpace: 5);
  }

  void _drawDashedPath(
    Canvas canvas,
    Path source,
    Paint paint, {
    required double dashLength,
    required double dashSpace,
  }) {
    for (final metric in source.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashLength;
        final extract = metric.extractPath(distance, math.min(next, metric.length));
        canvas.drawPath(extract, paint);
        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OsmRoutePainter oldDelegate) {
    return oldDelegate.start != start || oldDelegate.end != end;
  }
}
