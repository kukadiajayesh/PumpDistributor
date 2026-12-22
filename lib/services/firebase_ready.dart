import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

Future<void>? _pending;

/// Completes once the default Firebase app exists. Startup, the update check
/// and push setup all need it and run side by side, so they share one
/// initialization. A failed attempt is forgotten, so the next caller retries.
Future<void> ensureFirebaseReady() => _pending ??= _initialize();

Future<void> _initialize() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (_) {
    _pending = null;
    rethrow;
  }
}
