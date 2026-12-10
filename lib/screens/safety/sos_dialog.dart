import 'package:flutter/material.dart';
import '../../models/safety_models.dart';
import '../../services/sos_service.dart';
import '../../theme/app_theme.dart';

class SosDialog extends StatefulWidget {
  final String userId;
  final String userName;
  final String rideId;
  final String bookingId;
  final double? latitude;
  final double? longitude;
  final SosService sosService;

  const SosDialog({
    super.key,
    required this.userId,
    required this.userName,
    required this.rideId,
    this.bookingId = '',
    this.latitude,
    this.longitude,
    required this.sosService,
  });

  static Future<void> show(
    BuildContext context, {
    required String userId,
    required String userName,
    required String rideId,
    String bookingId = '',
    double? latitude,
    double? longitude,
    required SosService sosService,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => SosDialog(
        userId: userId,
        userName: userName,
        rideId: rideId,
        bookingId: bookingId,
        latitude: latitude,
        longitude: longitude,
        sosService: sosService,
      ),
    );
  }

  @override
  State<SosDialog> createState() => _SosDialogState();
}

class _SosDialogState extends State<SosDialog> {
  String _selectedReason = 'Emergency Assistance Needed';
  bool _isSending = false;
  SosAlertModel? _createdAlert;

  final List<String> _emergencyReasons = [
    'Emergency Assistance Needed',
    'Driver Route Deviation / Unsafe Driving',
    'Medical Emergency',
    'Vehicle Breakdown on Highway',
    'Harassment / Feeling Unsafe',
  ];

  Future<void> _triggerAlert() async {
    setState(() => _isSending = true);

    final alert = await widget.sosService.triggerSos(
      userId: widget.userId,
      userName: widget.userName,
      rideId: widget.rideId,
      bookingId: widget.bookingId,
      latitude: widget.latitude ?? 19.0178,
      longitude: widget.longitude ?? 72.8478,
      alertType: 'sos',
      description: _selectedReason,
    );

    setState(() {
      _isSending = false;
      _createdAlert = alert;
    });
  }

  @override
  Widget build(BuildContext context) {
    final contacts = widget.sosService.getContactsForUser(widget.userId);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _createdAlert == null
              ? _buildPreTriggerView(contacts)
              : _buildPostTriggerView(contacts),
        ),
      ),
    );
  }

  Widget _buildPreTriggerView(List<EmergencyContactModel> contacts) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(Icons.warning_rounded, color: Color(0xFFDC2626), size: 30),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SOS Emergency Alert',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF991B1B),
                    ),
                  ),
                  Text(
                    'Instant Safety Protocol & Location Broadcast',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: Color(0xFFD97706), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  contacts.isEmpty
                      ? 'No emergency contacts added yet! Police hotline (112) will be prioritized.'
                      : 'Triggering SOS will instantly broadcast your live GPS to ${contacts.length} emergency contact(s) & support hub.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Select Emergency Reason:',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 8),
        ..._emergencyReasons.map((reason) {
          final isSelected = _selectedReason == reason;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              onTap: () => setState(() => _selectedReason = reason),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFFEE2E2) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? const Color(0xFFDC2626) : AppTheme.border,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      size: 18,
                      color: isSelected ? const Color(0xFFDC2626) : AppTheme.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        reason,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected ? const Color(0xFF991B1B) : AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _isSending ? null : _triggerAlert,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 4,
            shadowColor: const Color(0xFFDC2626).withValues(alpha: 0.4),
          ),
          child: _isSending
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.crisis_alert_rounded, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'BROADCAST EMERGENCY SOS NOW',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildPostTriggerView(List<EmergencyContactModel> contacts) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFCA5A5)),
          ),
          child: Column(
            children: [
              const Icon(Icons.check_circle_rounded, color: Color(0xFFDC2626), size: 48),
              const SizedBox(height: 10),
              const Text(
                'SOS ALERT ACTIVE',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF991B1B),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Incident ID: ${_createdAlert?.alertId}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Broadcast Details:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.textPrimary),
              ),
              const SizedBox(height: 8),
              _buildDetailRow('Reason', _selectedReason),
              _buildDetailRow('Live Location', '${widget.latitude ?? 19.0178}° N, ${widget.longitude ?? 72.8478}° E'),
              _buildDetailRow('Status', 'Active & Monitoring'),
              _buildDetailRow('Notified', contacts.isEmpty ? 'National Helpline (112)' : '${contacts.length} contact(s) via SMS/Push'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.call_rounded, color: Color(0xFF059669)),
                label: const Text('Call 112', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF059669))),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Calling National Emergency Police Helpline 112...')),
                  );
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF059669), width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: () async {
                  if (_createdAlert != null) {
                    await widget.sosService.resolveSos(_createdAlert!.alertId);
                  }
                  if (mounted) Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Resolve SOS', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
