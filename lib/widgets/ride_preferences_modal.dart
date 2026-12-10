import 'package:flutter/material.dart';
import '../models/ride_preferences_models.dart';
import '../services/ride_preferences_service.dart';
import '../theme/app_theme.dart';

class RidePreferencesModal extends StatefulWidget {
  final String rideId;
  final ValueChanged<RidePreferencesModel>? onPreferencesApplied;

  const RidePreferencesModal({
    super.key,
    this.rideId = 'ride_mumbai_pune_1',
    this.onPreferencesApplied,
  });

  @override
  State<RidePreferencesModal> createState() => _RidePreferencesModalState();
}

class _RidePreferencesModalState extends State<RidePreferencesModal> {
  final RidePreferencesService _service = RidePreferencesService();
  late RidePreferencesModel _currentPrefs;
  String? _statusFeedback;

  @override
  void initState() {
    super.initState();
    _currentPrefs = _service.getPreferencesForRide(widget.rideId);
  }

  void _savePreferences() {
    _service.savePreferences(_currentPrefs);
    widget.onPreferencesApplied?.call(_currentPrefs);
    setState(() {
      _statusFeedback = 'Ride comfort & safety preferences saved successfully!';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEC4899).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.tune_rounded, color: Color(0xFFEC4899), size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ride Customization & Safety Preferences', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('Personalize Your Carpool Experience & In-Cabin Comfort', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    key: const ValueKey('close_preferences_modal_btn'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(height: 24),

              Expanded(
                child: ListView(
                  children: [
                    if (_statusFeedback != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFA5D6A7)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 18),
                            const SizedBox(width: 8),
                            Expanded(child: Text(_statusFeedback!, style: const TextStyle(color: Color(0xFF1B5E20), fontSize: 12))),
                          ],
                        ),
                      ),

                    // WOMEN-ONLY PINK POOL HERO CARD
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF472B6), Color(0xFFDB2777)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFDB2777).withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.female_rounded, color: Color(0xFFDB2777), size: 28),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Pink Pool — Women-Only Carpool',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Matches only with verified female drivers and female co-passengers.',
                                  style: TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            key: const ValueKey('pink_pool_switch'),
                            value: _currentPrefs.isLadiesOnly,
                            activeThumbColor: Colors.white,
                            activeTrackColor: const Color(0xFF831843),
                            onChanged: (val) {
                              setState(() {
                                _currentPrefs = _currentPrefs.copyWith(isLadiesOnly: val);
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // LUGGAGE CAPACITY
                    const Text('Luggage & Baggage Allowance', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _luggageOption('Compact', 'Handbag / Laptop', 'compact', Icons.backpack_outlined),
                        const SizedBox(width: 8),
                        _luggageOption('Standard', 'Cabin Trolley (10kg)', 'standard', Icons.luggage_outlined),
                        const SizedBox(width: 8),
                        _luggageOption('Heavy', 'Large Suitcase (25kg)', 'heavy', Icons.cases_outlined),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // CABIN COMFORT & ATMOSPHERE
                    const Text('In-Cabin Atmosphere & Preferences', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),

                    // Quiet Ride Switch
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.volume_off_rounded, color: AppTheme.primary, size: 22),
                              SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Quiet Ride Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  Text('Silent cruising with minimal calls/chatter for work or rest.', style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
                                ],
                              ),
                            ],
                          ),
                          Switch(
                            key: const ValueKey('quiet_ride_switch'),
                            value: _currentPrefs.isQuietRide,
                            onChanged: (val) {
                              setState(() => _currentPrefs = _currentPrefs.copyWith(isQuietRide: val));
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Pet Friendly Switch
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.pets_rounded, color: Color(0xFFD97706), size: 22),
                              SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Pet-Friendly Vehicle', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  Text('Allows small domestic pets in carriers.', style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
                                ],
                              ),
                            ],
                          ),
                          Switch(
                            key: const ValueKey('pet_friendly_switch'),
                            value: _currentPrefs.allowsPets,
                            onChanged: (val) {
                              setState(() => _currentPrefs = _currentPrefs.copyWith(allowsPets: val));
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // AIR CONDITIONING SETTING
                    const Text('Air Conditioning & Climate', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _acOption('Full AC', 'full_ac', Icons.ac_unit_rounded),
                        const SizedBox(width: 8),
                        _acOption('Mild AC', 'mild_ac', Icons.thermostat_rounded),
                        const SizedBox(width: 8),
                        _acOption('Natural Air', 'natural_air', Icons.air_rounded),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // SAVE BUTTON
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        key: const ValueKey('save_preferences_btn'),
                        onPressed: _savePreferences,
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: const Text('Save & Apply Ride Preferences', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEC4899),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _luggageOption(String label, String subtitle, String value, IconData icon) {
    final isSelected = _currentPrefs.luggageCapacity == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _currentPrefs = _currentPrefs.copyWith(luggageCapacity: value)),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFDF2F8) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? const Color(0xFFEC4899) : AppTheme.border,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? const Color(0xFFEC4899) : Colors.grey.shade600, size: 22),
              const SizedBox(height: 6),
              Text(label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isSelected ? const Color(0xFFBE185D) : Colors.black87)),
              const SizedBox(height: 2),
              Text(subtitle, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _acOption(String label, String value, IconData icon) {
    final isSelected = _currentPrefs.acSetting == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _currentPrefs = _currentPrefs.copyWith(acSetting: value)),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFDF2F8) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? const Color(0xFFEC4899) : AppTheme.border,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: isSelected ? const Color(0xFFEC4899) : Colors.grey.shade600, size: 16),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isSelected ? const Color(0xFFBE185D) : Colors.black87)),
            ],
          ),
        ),
      ),
    );
  }
}
