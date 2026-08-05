import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../repositories/in_memory_pump_repository.dart';
import '../repositories/pump_repository.dart';
import '../repositories/supabase_pump_repository.dart';
import 'auth_service.dart';

/// Chooses between the real Supabase backend and the in-memory stand-in, and
/// hands the rest of the app a repository + auth pair without it needing to
/// know which one it got.
///
/// Credentials come from `--dart-define`, never from source control:
///
/// ```
/// flutter run \
///   --dart-define=SUPABASE_URL=https://<project>.supabase.co \
///   --dart-define=SUPABASE_ANON_KEY=<anon key>
/// ```
///
/// With neither define present the app runs exactly as it did before this
/// change — seeded demo data, `pump1234` sign-in, no network — which is what
/// keeps the widget tests hermetic.
class Backend {
  Backend._({
    required this.repository,
    required this.auth,
    required this.isLive,
  });

  final PumpRepository repository;
  final AuthService auth;

  /// True when a Supabase project is configured and reachable.
  final bool isLive;

  static const _url = String.fromEnvironment('SUPABASE_URL');

  /// Supabase renamed the anon key to the publishable key; accept either
  /// define so existing scripts keep working.
  static const _publishableKey = bool.hasEnvironment('SUPABASE_PUBLISHABLE_KEY')
      ? String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY')
      : String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured => _url.isNotEmpty && _publishableKey.isNotEmpty;

  /// In-memory backend. Used by tests and as the fallback when Supabase is not
  /// configured or fails to start.
  factory Backend.offline() => Backend._(
    repository: InMemoryPumpRepository(),
    auth: InMemoryAuthService(),
    isLive: false,
  );

  /// Initialises Supabase when configured, otherwise returns [Backend.offline].
  /// Never throws: a backend that cannot start falls back to offline rather
  /// than blocking the app on a black screen.
  static Future<Backend> create() async {
    if (!isConfigured) {
      debugPrint(
        'Supabase not configured — running on in-memory demo data. '
        'Pass --dart-define=SUPABASE_URL=... and '
        '--dart-define=SUPABASE_PUBLISHABLE_KEY=... to connect to a real '
        'project.',
      );
      return Backend.offline();
    }

    try {
      await Supabase.initialize(url: _url, publishableKey: _publishableKey);
      final client = Supabase.instance.client;
      final auth = SupabaseAuthService(client);
      await auth.restore();

      return Backend._(
        repository: SupabasePumpRepository(client),
        auth: auth,
        isLive: true,
      );
    } catch (error, stack) {
      debugPrint('Supabase init failed, falling back to demo data: $error');
      debugPrintStack(stackTrace: stack);
      return Backend.offline();
    }
  }
}
