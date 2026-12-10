import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../utils/platform_storage.dart';
import '../models/safety_models.dart';

class SosService {
  static final SosService instance = SosService._internal();

  static const String _projectId = 'commuteshare-f5297';
  static const String _apiKey = 'AIzaSyBqebWLFmez9WAew2CMJlT3Bgnbvx2liMk';
  static const String _alertsUrl =
      'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/sos_alerts';
  static const String _contactsUrl =
      'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/emergency_contacts';

  final List<EmergencyContactModel> _contacts = [];
  final List<SosAlertModel> _alerts = [];
  SosAlertModel? _activeAlert;

  SosService() {
    _loadFromStorage();
  }

  SosService._internal() {
    _loadFromStorage();
  }

  SosAlertModel? get activeAlert => _activeAlert;
  List<EmergencyContactModel> get contacts => List.unmodifiable(_contacts);
  List<SosAlertModel> get alerts => List.unmodifiable(_alerts);

  void _loadFromStorage() {
    if (kIsWeb) {
      try {
        final raw = PlatformStorage.getItem('cs_emergency_contacts');
        if (raw != null && raw.isNotEmpty) {
          final List<dynamic> decoded = jsonDecode(raw);
          _contacts.clear();
          for (final item in decoded) {
            _contacts.add(EmergencyContactModel.fromMap(Map<String, dynamic>.from(item)));
          }
        }
        final alertRaw = PlatformStorage.getItem('cs_sos_alerts');
        if (alertRaw != null && alertRaw.isNotEmpty) {
          final List<dynamic> decoded = jsonDecode(alertRaw);
          _alerts.clear();
          for (final item in decoded) {
            final alert = SosAlertModel.fromMap(Map<String, dynamic>.from(item));
            _alerts.add(alert);
            if (alert.status == 'active') {
              _activeAlert = alert;
            }
          }
        }
      } catch (e) {
        debugPrint('Error loading SOS data: $e');
      }
    }
  }

  void _persistToStorage() {
    if (kIsWeb) {
      try {
        PlatformStorage.setItem('cs_emergency_contacts',
            jsonEncode(_contacts.map((c) => c.toMap()).toList()));
        PlatformStorage.setItem('cs_sos_alerts',
            jsonEncode(_alerts.map((a) => a.toMap()).toList()));
      } catch (e) {
        debugPrint('Error saving SOS data: $e');
      }
    }
  }

  // Emergency Contact Management
  Future<EmergencyContactModel> addEmergencyContact({
    required String userId,
    required String name,
    required String phone,
    String relationship = 'Emergency Contact',
  }) async {
    final contact = EmergencyContactModel(
      contactId: 'ec_${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(999)}',
      userId: userId,
      name: name,
      phone: phone,
      relationship: relationship,
      addedAt: DateTime.now(),
    );

    _contacts.add(contact);
    _persistToStorage();

    // Push to Firestore
    try {
      final url = '$_contactsUrl/${contact.contactId}?key=$_apiKey';
      final fields = <String, dynamic>{
        'contactId': {'stringValue': contact.contactId},
        'userId': {'stringValue': contact.userId},
        'name': {'stringValue': contact.name},
        'phone': {'stringValue': contact.phone},
        'relationship': {'stringValue': contact.relationship},
        'addedAt': {'stringValue': contact.addedAt.toIso8601String()},
      };
      await http.patch(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'fields': fields}),
      );
    } catch (e) {
      debugPrint('Error saving emergency contact to Firestore: $e');
    }

    return contact;
  }

  void removeEmergencyContact(String contactId) {
    _contacts.removeWhere((c) => c.contactId == contactId);
    _persistToStorage();

    // Delete from Firestore
    try {
      http.delete(Uri.parse('$_contactsUrl/$contactId?key=$_apiKey'));
    } catch (_) {}
  }

  List<EmergencyContactModel> getContactsForUser(String userId) {
    return _contacts.where((c) => c.userId == userId).toList();
  }

  // SOS Alert System
  Future<SosAlertModel> triggerSos({
    required String userId,
    required String userName,
    required String rideId,
    String bookingId = '',
    double? latitude,
    double? longitude,
    String alertType = 'sos',
    String? description,
  }) async {
    final alert = SosAlertModel(
      alertId: 'sos_${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(999)}',
      userId: userId,
      userName: userName,
      rideId: rideId,
      bookingId: bookingId,
      latitude: latitude,
      longitude: longitude,
      alertType: alertType,
      status: 'active',
      description: description,
      triggeredAt: DateTime.now(),
      notifiedContacts: _contacts.where((c) => c.userId == userId).map((c) => c.phone).toList(),
    );

    _activeAlert = alert;
    _alerts.insert(0, alert);
    _persistToStorage();

    // Push to Firestore
    try {
      final url = '$_alertsUrl/${alert.alertId}?key=$_apiKey';
      final fields = <String, dynamic>{
        'alertId': {'stringValue': alert.alertId},
        'userId': {'stringValue': alert.userId},
        'userName': {'stringValue': alert.userName},
        'rideId': {'stringValue': alert.rideId},
        'bookingId': {'stringValue': alert.bookingId},
        'alertType': {'stringValue': alert.alertType},
        'status': {'stringValue': alert.status},
        'triggeredAt': {'stringValue': alert.triggeredAt.toIso8601String()},
      };
      if (alert.latitude != null) fields['latitude'] = {'doubleValue': alert.latitude};
      if (alert.longitude != null) fields['longitude'] = {'doubleValue': alert.longitude};
      if (alert.description != null) fields['description'] = {'stringValue': alert.description};
      await http.patch(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'fields': fields}),
      );
      debugPrint('SOS Alert pushed to Firestore: ${alert.alertId}');
    } catch (e) {
      debugPrint('Error pushing SOS alert: $e');
    }

    return alert;
  }

  Future<void> resolveSos(String alertId) async {
    final idx = _alerts.indexWhere((a) => a.alertId == alertId);
    if (idx != -1) {
      _alerts[idx] = _alerts[idx].copyWith(
        status: 'resolved',
        resolvedAt: DateTime.now(),
      );
      if (_activeAlert?.alertId == alertId) {
        _activeAlert = null;
      }
      _persistToStorage();

      try {
        final url = '$_alertsUrl/$alertId?updateMask.fieldPaths=status&updateMask.fieldPaths=resolvedAt&key=$_apiKey';
        await http.patch(
          Uri.parse(url),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'fields': {
              'status': {'stringValue': 'resolved'},
              'resolvedAt': {'stringValue': DateTime.now().toIso8601String()},
            }
          }),
        );
      } catch (_) {}
    }
  }
}
