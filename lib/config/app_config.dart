import 'package:firebase_core/firebase_core.dart';

/// Application-wide compile-time configuration loaded via `--dart-define`.
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://alfarisauliarahman.github.io/kasirdigital-3006-api',
  );

  static const FirebaseConfig firebase = FirebaseConfig();
}

/// Firebase client configuration injected at build/run time via `--dart-define`.
class FirebaseConfig {
  const FirebaseConfig({
    this.apiKey = const String.fromEnvironment('FIREBASE_API_KEY'),
    this.appId = const String.fromEnvironment('FIREBASE_APP_ID'),
    this.messagingSenderId = const String.fromEnvironment(
      'FIREBASE_MESSAGING_SENDER_ID',
    ),
    this.projectId = const String.fromEnvironment('FIREBASE_PROJECT_ID'),
    this.storageBucket = const String.fromEnvironment(
      'FIREBASE_STORAGE_BUCKET',
    ),
  });

  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String projectId;
  final String storageBucket;

  /// Returns `true` when all required Firebase Android options are provided.
  bool get isConfigured =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      projectId.isNotEmpty;

  /// Builds [FirebaseOptions] for Android initialization.
  FirebaseOptions get androidOptions => FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    storageBucket: storageBucket.isEmpty ? null : storageBucket,
  );
}
