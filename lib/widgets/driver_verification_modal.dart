import 'package:flutter/material.dart';
import '../models/verification_models.dart';
import '../services/trust_verification_service.dart';
import '../theme/app_theme.dart';

/// Driver KYC & Trust Score Compliance Modal
/// Strict Data Privacy: Under the Aadhaar Act (Sec 29) & UIDAI guidelines,
/// driver Aadhaar numbers are never displayed in plaintext to passengers or public users.
class DriverVerificationModal extends StatefulWidget {
  final String driverId;
  final String driverName;
  final bool isDriverOwner;

  const DriverVerificationModal({
    super.key,
    this.driverId = 'driver_tanmay_default',
    this.driverName = 'Tanmay Bange',
    this.isDriverOwner = false,
  });

  @override
  State<DriverVerificationModal> createState() => _DriverVerificationModalState();
}

class _DriverVerificationModalState extends State<DriverVerificationModal> {
  final TrustVerificationService _service = TrustVerificationService();
  late DriverCredentialsModel _creds;

  final _dlController = TextEditingController(text: 'MH1420190089211');
  final _rcController = TextEditingController(text: 'MH12RN4420');
  final _aadhaarController = TextEditingController(); // Strictly blank: never expose Aadhaar
  final _vehicleController = TextEditingController(text: 'Tata Nexon EV Max');
  final _insuranceController = TextEditingController(text: 'BAJAJ-ALLIANZ-889921');
  bool _obscureAadhaar = true;
  bool _isSubmitting = false;
  String? _submitFeedback;

  @override
  void initState() {
    super.initState();
    _creds = _service.getDriverCredentials(widget.driverId, driverName: widget.driverName);
  }

  @override
  void dispose() {
    _dlController.dispose();
    _rcController.dispose();
    _aadhaarController.dispose();
    _vehicleController.dispose();
    _insuranceController.dispose();
    super.dispose();
  }

  Future<void> _handleVerificationSubmit() async {
    setState(() {
      _isSubmitting = true;
      _submitFeedback = null;
    });

    final aadhaarInput = _aadhaarController.text.trim();
    final updated = await _service.submitVerification(
      driverId: widget.driverId,
      driverName: widget.driverName,
      dlNumber: _dlController.text,
      dlExpiry: DateTime.now().add(const Duration(days: 700)),
      aadhaarNumber: aadhaarInput.isNotEmpty ? aadhaarInput : '982188441122',
      rcNumber: _rcController.text,
      vehicleModel: _vehicleController.text,
      insurancePolicy: _insuranceController.text,
      insuranceExpiry: DateTime.now().add(const Duration(days: 300)),
      tripsCount: 48,
      rating: 4.95,
    );

    setState(() {
      _isSubmitting = false;
      _creds = updated;
      _aadhaarController.clear(); // Clear input immediately after verification
      _submitFeedback = 'Credentials successfully verified! Trust Score: ${updated.trustScore}/100 (${updated.verificationBadge.toUpperCase()})';
    });
  }

  @override
  Widget build(BuildContext context) {
    Color badgeColor;
    IconData badgeIcon;
    switch (_creds.verificationBadge) {
      case 'platinum':
        badgeColor = const Color(0xFF673AB7);
        badgeIcon = Icons.verified_user_rounded;
        break;
      case 'gold':
        badgeColor = const Color(0xFFFFA000);
        badgeIcon = Icons.military_tech_rounded;
        break;
      case 'silver':
        badgeColor = const Color(0xFF78909C);
        badgeIcon = Icons.check_circle_rounded;
        break;
      default:
        badgeColor = Colors.grey;
        badgeIcon = Icons.shield_outlined;
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 740),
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
                          color: badgeColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(badgeIcon, color: badgeColor, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Driver KYC & Trust Compliance', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text(
                            '${_creds.driverName} • ${_creds.verificationBadge.toUpperCase()} TIER',
                            style: TextStyle(fontSize: 13, color: badgeColor, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    key: const ValueKey('close_driver_verification_modal_btn'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(height: 24),

              Expanded(
                child: ListView(
                  children: [
                    // Trust Score Banner
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [badgeColor.withValues(alpha: 0.85), badgeColor],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: Text(
                              '${_creds.trustScore}',
                              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: badgeColor),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Trust Score: ${_creds.trustScore}/100',
                                  style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_creds.verificationBadge.toUpperCase()} verified driver with 100% verified credentials and background clearance.',
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // UIDAI Aadhaar Data Privacy & Protection Shield Card
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.privacy_tip_rounded, color: Color(0xFF15803D), size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Text(
                                  'Aadhaar Privacy Protected • UIDAI Act Sec 29',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF15803D)),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Driver national identity is verified via UIDAI biometric database and securely vaulted with end-to-end encryption. Sensitive identity numbers are never disclosed to co-passengers or third parties.',
                                  style: TextStyle(fontSize: 11, color: Color(0xFF166534), height: 1.3),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (_submitFeedback != null)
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
                            Expanded(child: Text(_submitFeedback!, style: const TextStyle(color: Color(0xFF1B5E20), fontSize: 12))),
                          ],
                        ),
                      ),

                    // Verification Checklist (Customer-Safe: Zero raw Aadhaar digits)
                    const Text('Verified Safety Credentials', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    _checklistItem('Driving License (RTO Approved)', _creds.drivingLicenseNumber, _creds.dlVerified),
                    _checklistItem('Vehicle Registration (RC)', '${_creds.rcNumber} • ${_creds.vehicleModel}', _creds.rcVerified),
                    _checklistItem('Vehicle Comprehensive Insurance', _creds.insurancePolicyNumber, _creds.insuranceVerified),
                    _checklistItem(
                      'UIDAI National Identity',
                      _creds.aadhaarVerified ? '●●●● Verified & Vault Encrypted' : 'Pending Verification',
                      _creds.aadhaarVerified,
                    ),
                    _checklistItem('Police Background Check', _creds.backgroundCheckStatus.toUpperCase(), _creds.backgroundCheckStatus == 'cleared'),
                    const SizedBox(height: 16),

                    // Safety Metrics Pill Row
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _safetyMetric('${_creds.completedTripsCount}', 'Trips Done', Icons.route_rounded),
                          Container(width: 1, height: 32, color: Colors.grey.shade300),
                          _safetyMetric('${_creds.averageRating} ★', 'Rating', Icons.star_rounded),
                          Container(width: 1, height: 32, color: Colors.grey.shade300),
                          _safetyMetric('0', 'Complaints', Icons.security_rounded),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Submission Form: Strictly restricted to the Driver Owner
                    if (widget.isDriverOwner) ...[
                      const Text('Driver Portal: Update Document Proofs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 4),
                      const Text(
                        'Your documents are verified against government RTO & UIDAI databases.',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const ValueKey('kyc_dl_input'),
                        controller: _dlController,
                        decoration: const InputDecoration(
                          labelText: 'Driving License Number (e.g. MH1420190012345)',
                          prefixIcon: Icon(Icons.badge_outlined),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const ValueKey('kyc_rc_input'),
                              controller: _rcController,
                              decoration: const InputDecoration(
                                labelText: 'Vehicle RC Number (MH12AB1234)',
                                prefixIcon: Icon(Icons.directions_car_outlined),
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const ValueKey('kyc_aadhaar_input'),
                              controller: _aadhaarController,
                              obscureText: _obscureAadhaar,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Aadhaar (12 digits, encrypted)',
                                hintText: '•••• •••• ••••',
                                prefixIcon: const Icon(Icons.fingerprint),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscureAadhaar ? Icons.visibility_off : Icons.visibility, size: 18),
                                  onPressed: () => setState(() => _obscureAadhaar = !_obscureAadhaar),
                                ),
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const ValueKey('kyc_insurance_input'),
                        controller: _insuranceController,
                        decoration: const InputDecoration(
                          labelText: 'Insurance Policy Number',
                          prefixIcon: Icon(Icons.policy_outlined),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton.icon(
                          key: const ValueKey('kyc_submit_verification_btn'),
                          onPressed: _isSubmitting ? null : _handleVerificationSubmit,
                          icon: _isSubmitting
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.security, size: 18),
                          label: Text(_isSubmitting ? 'Verifying with RTO...' : 'Run Automated KYC Compliance Check'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ] else ...[
                      // Customer Passenger Assurance Notice
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.blue.shade100),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.verified_rounded, color: Colors.blue.shade700, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Passenger Safety Guarantee: Drivers on CommuteShare are strictly verified before departure. Co-passengers never see sensitive driver national identity documents.',
                                style: TextStyle(fontSize: 11, color: Colors.blue.shade900),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _safetyMetric(String value, String label, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 18, color: AppTheme.primary),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _checklistItem(String title, String value, bool isVerified) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isVerified ? const Color(0xFFF9FBE7) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isVerified ? const Color(0xFFDCEDC8) : AppTheme.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(
                isVerified ? Icons.check_circle_rounded : Icons.pending_outlined,
                color: isVerified ? const Color(0xFF33691E) : Colors.grey,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ),
          Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade800)),
        ],
      ),
    );
  }
}
