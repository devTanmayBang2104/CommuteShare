import 'package:flutter/material.dart';
import '../models/highway_restaurant_model.dart';
import '../services/highway_restaurant_service.dart';
import '../theme/app_theme.dart';

/// Interactive Customer Highway Restaurant & Pitstop Explorer
/// Displays 2,500+ real, verified highway eateries, dhabas, and cafes across Maharashtra
/// with instant filtering, search, and stop suggestion.
class RouteRestaurantExplorerWidget extends StatefulWidget {
  final String? initialCorridor;
  final String? originCity;
  final String? destinationCity;
  final Function(HighwayRestaurantModel restaurant)? onSuggestStop;

  const RouteRestaurantExplorerWidget({
    super.key,
    this.initialCorridor,
    this.originCity,
    this.destinationCity,
    this.onSuggestStop,
  });

  @override
  State<RouteRestaurantExplorerWidget> createState() =>
      _RouteRestaurantExplorerWidgetState();
}

class _RouteRestaurantExplorerWidgetState
    extends State<RouteRestaurantExplorerWidget> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCorridor = 'All';
  bool _filterPureVeg = false;
  bool _filterEvCharging = false;
  bool _filterOpen24Hours = false;
  bool _filterMinRating45 = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCorridor != null && widget.initialCorridor!.isNotEmpty) {
      _selectedCorridor = widget.initialCorridor!;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    List<HighwayRestaurantModel> restaurants;

    if (widget.originCity != null &&
        widget.destinationCity != null &&
        _selectedCorridor == 'This Carpool Route') {
      restaurants = HighwayRestaurantService.getRestaurantsForRide(
        widget.originCity!,
        widget.destinationCity!,
      );
      if (_filterPureVeg) restaurants = restaurants.where((r) => r.isPureVeg).toList();
      if (_filterEvCharging) restaurants = restaurants.where((r) => r.hasEvCharging).toList();
      if (_filterOpen24Hours) restaurants = restaurants.where((r) => r.isOpen24Hours).toList();
      if (_filterMinRating45) restaurants = restaurants.where((r) => r.rating >= 4.5).toList();
      if (_searchController.text.trim().isNotEmpty) {
        final q = _searchController.text.trim().toLowerCase();
        restaurants = restaurants.where((r) =>
          r.name.toLowerCase().contains(q) ||
          r.cuisine.toLowerCase().contains(q) ||
          r.specialties.any((s) => s.toLowerCase().contains(q))
        ).toList();
      }
    } else {
      restaurants = HighwayRestaurantService.search(
        query: _searchController.text,
        corridor: _selectedCorridor == 'All' ? null : _selectedCorridor,
        pureVegOnly: _filterPureVeg,
        evChargingOnly: _filterEvCharging,
        open24HoursOnly: _filterOpen24Hours,
        minRating45: _filterMinRating45,
      );
    }

    final corridors = [
      if (widget.originCity != null && widget.destinationCity != null)
        'This Carpool Route',
      'All',
      ...HighwayRestaurantService.getCorridors(),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle & Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFA7F3D0)),
                          ),
                          child: const Icon(
                            Icons.restaurant_menu_rounded,
                            color: Color(0xFF059669),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Highway Pitstops & Route Food',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${HighwayRestaurantService.totalCount} Real Verified Eateries & Dhabas',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Search Bar
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search by dish (Misal, Thali, Pizza) or restaurant...',
                    hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13.5),
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF64748B), size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Corridor Horizontal Tabs
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: corridors.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final corr = corridors[idx];
                      final isSelected = _selectedCorridor == corr;
                      return ChoiceChip(
                        label: Text(
                          corr == 'All'
                              ? 'All Corridors (${HighwayRestaurantService.totalCount})'
                              : corr,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected ? Colors.white : const Color(0xFF475569),
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: const Color(0xFF0F172A),
                        backgroundColor: const Color(0xFFF1F5F9),
                        showCheckmark: false,
                        side: BorderSide(
                          color: isSelected ? Colors.transparent : const Color(0xFFE2E8F0),
                        ),
                        onSelected: (selected) {
                          if (selected) setState(() => _selectedCorridor = corr);
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),

                // Smart Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        avatar: const Icon(Icons.eco_rounded, size: 14, color: Color(0xFF16A34A)),
                        label: const Text('🌱 Pure Veg'),
                        selected: _filterPureVeg,
                        selectedColor: const Color(0xFFDCFCE7),
                        checkmarkColor: const Color(0xFF16A34A),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _filterPureVeg ? const Color(0xFF15803D) : const Color(0xFF475569),
                        ),
                        onSelected: (val) => setState(() => _filterPureVeg = val),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        avatar: const Icon(Icons.bolt_rounded, size: 14, color: Color(0xFF0284C7)),
                        label: const Text('⚡ EV Fast Charging'),
                        selected: _filterEvCharging,
                        selectedColor: const Color(0xFFE0F2FE),
                        checkmarkColor: const Color(0xFF0284C7),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _filterEvCharging ? const Color(0xFF0369A1) : const Color(0xFF475569),
                        ),
                        onSelected: (val) => setState(() => _filterEvCharging = val),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        avatar: const Icon(Icons.access_time_filled_rounded, size: 14, color: Color(0xFFD97706)),
                        label: const Text('🕒 24/7 Open'),
                        selected: _filterOpen24Hours,
                        selectedColor: const Color(0xFFFEF3C7),
                        checkmarkColor: const Color(0xFFD97706),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _filterOpen24Hours ? const Color(0xFFB45309) : const Color(0xFF475569),
                        ),
                        onSelected: (val) => setState(() => _filterOpen24Hours = val),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        avatar: const Icon(Icons.star_rounded, size: 14, color: Color(0xFFEAB308)),
                        label: const Text('⭐ 4.5+ Rating'),
                        selected: _filterMinRating45,
                        selectedColor: const Color(0xFFFEF9C3),
                        checkmarkColor: const Color(0xFFCA8A04),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _filterMinRating45 ? const Color(0xFFA16207) : const Color(0xFF475569),
                        ),
                        onSelected: (val) => setState(() => _filterMinRating45 = val),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Result Count Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            color: const Color(0xFFF1F5F9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Showing ${restaurants.length} verified real highway stops',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF475569),
                  ),
                ),
                if (_selectedCorridor != 'All')
                  InkWell(
                    onTap: () => setState(() => _selectedCorridor = 'All'),
                    child: const Text(
                      'Clear Filter',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Restaurant List
          Expanded(
            child: restaurants.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.no_meals_rounded, size: 52, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text(
                          'No restaurants matched your filters',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Try clearing search terms or selecting another corridor.',
                          style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: restaurants.length,
                    itemBuilder: (context, index) {
                      final rest = restaurants[index];
                      return _buildRestaurantCard(context, rest);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRestaurantCard(BuildContext context, HighwayRestaurantModel rest) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Name, veg indicator, rating
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: rest.isPureVeg ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: rest.isPureVeg ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rest.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${rest.cuisine} • ${rest.priceRange} (${rest.avgCostForTwo} for 2)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded, size: 15, color: Color(0xFFD97706)),
                    const SizedBox(width: 3),
                    Text(
                      rest.rating.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF92400E),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '(${rest.ratingCount > 1000 ? "${(rest.ratingCount / 1000).toStringAsFixed(1)}k" : rest.ratingCount})',
                      style: const TextStyle(fontSize: 10.5, color: Color(0xFFB45309)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Route & Location
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '🛣️ ${rest.highwayName}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '📍 ${rest.location}, ${rest.city}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Signature Specialties
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: rest.specialties.map((dish) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  '🍽️ $dish',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF991B1B),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),

          // Amenities row
          Row(
            children: [
              if (rest.hasEvCharging) ...[
                _buildAmenityBadge(Icons.bolt_rounded, 'EV Charger', const Color(0xFF0284C7)),
                const SizedBox(width: 6),
              ],
              if (rest.isOpen24Hours) ...[
                _buildAmenityBadge(Icons.nightlight_round, '24/7 Open', const Color(0xFFD97706)),
                const SizedBox(width: 6),
              ],
              if (rest.hasCleanWashroom) ...[
                _buildAmenityBadge(Icons.wc_rounded, 'Clean WC', const Color(0xFF059669)),
                const SizedBox(width: 6),
              ],
              const Spacer(),
              // Suggest Stop Button
              ElevatedButton.icon(
                icon: const Icon(Icons.add_location_alt_rounded, size: 14),
                label: const Text('Suggest Stop', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: () {
                  if (widget.onSuggestStop != null) {
                    widget.onSuggestStop!(rest);
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Suggested stop at "${rest.name}" to driver!'),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: const Color(0xFF0F172A),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAmenityBadge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Helper modal opener for customer to browse all 2,500+ real Maharashtra restaurants
void showHighwayRestaurantModal(
  BuildContext context, {
  String? initialCorridor,
  String? originCity,
  String? destinationCity,
  Function(HighwayRestaurantModel)? onSuggestStop,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => FractionallySizedBox(
      heightFactor: 0.88,
      child: RouteRestaurantExplorerWidget(
        initialCorridor: initialCorridor,
        originCity: originCity,
        destinationCity: destinationCity,
        onSuggestStop: onSuggestStop,
      ),
    ),
  );
}
