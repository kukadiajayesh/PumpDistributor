import 'dart:async';

import 'package:flutter/material.dart';
import 'router.dart';
import 'services/backend.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'screens/system/loading_screen.dart';

void main() {
  // Supabase.initialize touches platform channels, so the binding has to exist
  // before Backend.create() runs.
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PumpWarrantyApp());
}

class PumpWarrantyApp extends StatelessWidget {
  const PumpWarrantyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pump Warranty',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const _PhoneFrame(child: _AppRoot()),
    );
  }
}

/// Keeps the app at a phone-like width on desktop/web windows so this
/// Android-shaped design (412x892 reference) still reads correctly there.
class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.outerBackground,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: child,
        ),
      ),
    );
  }
}

class _AppRoot extends StatefulWidget {
  const _AppRoot();

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  AppState? _state;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  /// Connects to Supabase when it is configured, otherwise falls back to the
  /// in-memory demo data, then builds the app state around whichever it got.
  Future<void> _boot() async {
    final results = await Future.wait([
      Backend.create(),
      // Hold the loading skeleton briefly so it does not flash on a fast
      // connection — the one authentic place that screen belongs, per the
      // source design's own description of it.
      Future<void>.delayed(const Duration(milliseconds: 600)),
    ]);
    if (!mounted) return;

    final backend = results.first as Backend;
    final state = AppState(repository: backend.repository, auth: backend.auth);

    // A still-valid session skips sign-in and lands on the role's home screen.
    final restored = backend.auth.currentUser;
    if (restored != null) {
      state.user = restored;
      state.role = restored.role.uiKey;
      state.screen = restored.homeScreen;
      unawaited(state.refreshStock());
    }

    state.addListener(_onStateChanged);
    setState(() => _state = state);
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _state?.removeListener(_onStateChanged);
    _state?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null) return const LoadingScreen();
    return AppRouter(state: state);
  }
}
