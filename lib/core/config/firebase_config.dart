import 'package:firebase_auth/firebase_auth.dart';

/// Centralized Firebase configuration helper.
/// Supports `--dart-define=FIREBASE_API_KEY=...` overrides and authenticated REST headers.
class FirebaseConfig {
  static const String projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'commuteshare-f5297',
  );

  static const String apiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: 'AIzaSyBqebWLFmez9WAew2CMJlT3Bgnbvx2liMk',
  );

  static const String appId = String.fromEnvironment(
    'FIREBASE_APP_ID',
    defaultValue: '1:743717963525:android:eb814c012d31e9a5bad96c',
  );

  static const String messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '743717963525',
  );

  static const String storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
    defaultValue: 'commuteshare-f5297.firebasestorage.app',
  );

  static String get firestoreDocumentsRoot =>
      'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents';

  static String collectionUrl(String collection) =>
      '$firestoreDocumentsRoot/$collection';

  static String commitUrl() => '$firestoreDocumentsRoot:commit';

  static String queryUrl() => '$firestoreDocumentsRoot:runQuery';

  static const String functionsRegion = String.fromEnvironment(
    'FIREBASE_FUNCTIONS_REGION',
    defaultValue: 'us-central1',
  );

  static String cloudFunctionUrl(String functionName) =>
      'https://$functionsRegion-$projectId.cloudfunctions.net/$functionName';

  /// Builds request headers attaching the signed-in Firebase ID token when available.
  static Future<Map<String, String>> authHeaders(
    FirebaseAuth? auth, {
    bool jsonContent = true,
  }) async {
    final headers = <String, String>{};
    if (jsonContent) {
      headers['Content-Type'] = 'application/json';
    }
    try {
      final user = auth?.currentUser;
      if (user != null) {
        final token = await user.getIdToken();
        if (token != null && token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        }
      }
    } catch (_) {}
    return headers;
  }
}

/// Typed exception for non-2xx Cloud Firestore REST responses.
class FirestoreHttpException implements Exception {
  final int statusCode;
  final String body;
  final String operation;

  const FirestoreHttpException({
    required this.statusCode,
    required this.body,
    this.operation = 'Firestore REST request',
  });

  bool get isClientError => statusCode >= 400 && statusCode < 500;
  bool get isServerError => statusCode >= 500;
  bool get isUnauthorized => statusCode == 401 || statusCode == 403;
  bool get isConflict => statusCode == 409;

  @override
  String toString() =>
      'FirestoreHttpException($statusCode on $operation): $body';
}
