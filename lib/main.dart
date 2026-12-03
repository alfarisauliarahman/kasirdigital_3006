import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'config/app_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (AppConfig.firebase.isConfigured) {
    try {
      await Firebase.initializeApp(options: AppConfig.firebase.androidOptions);
    } catch (_) {
      // Allow AuthGate and LoginScreen to surface clear status without crashing.
    }
  }

  runApp(const KasirDigitalApp());
}
