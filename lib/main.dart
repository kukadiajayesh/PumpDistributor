import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'router.dart';
import 'config/app_flavor.dart';
import 'services/backend.dart';
import 'services/notification_service.dart';
import 'services/upgrade_service.dart';
import 'models/upgrade_config.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'screens/system/loading_screen.dart';

void main() => bootstrap(AppFlavorConfig.admin);

/// Shared entrypoint for every flavor's `main_*.dart` — sets the running
/// flavor before anything reads [AppFlavorConfig.current] or
/// [AppColors.header].
void bootstrap(AppFlavorConfig config) {
  AppFlavorConfig.current = config;
  AppColors.header = config.headerColor;
  // Supabase.initialize touches platform channels, so the binding has to exist
  // before Backend.create() runs.
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VedaryaApp());
}

class VedaryaApp extends StatelessWidget {
  const VedaryaApp({super.key});

  @override
  Widget build(BuildContext context) {
    // restorationScopeId is what opts the app into Android's saved-instance
    // state. Without it nothing below is ever asked to save, and a
    // low-memory kill takes the whole session with it.
    return MaterialApp(
      title: AppFlavorConfig.current.appTitle,
      debugShowCheckedModeBanner: false,
      restorationScopeId: 'pumpWarranty',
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

class _AppRootState extends State<_AppRoot> with RestorationMixin {
  AppState? _state;

  /// The whole restorable slice, as JSON. One property rather than a dozen
  /// because it is written and read as a unit, and the payload is small.
  final RestorableString _session = RestorableString('');

  /// Set during [restoreState], consumed once [_boot] knows whether there is
  /// a session to restore into.
  Map<String, dynamic>? _pending;
  bool _booted = false;

  @override
  String get restorationId => 'appRoot';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_session, 'session');
    if (_session.value.isEmpty) return;
    try {
      _pending = (jsonDecode(_session.value) as Map).cast<String, dynamic>();
    } on FormatException {
      // A payload from an older build. Start clean rather than crash on boot.
      _pending = null;
      _session.value = '';
    }
    if (_booted) _applyPending();
  }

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
      UpgradeService.checkForUpgrade(),
      // Hold the loading skeleton briefly so it does not flash on a fast
      // connection — the one authentic place that screen belongs, per the
      // source design's own description of it.
      Future<void>.delayed(const Duration(milliseconds: 600)),
    ]);
    if (!mounted) return;

    final backend = results[0] as Backend;
    final upgradeConfig = results[1] as UpgradeConfig?;

    final state = AppState(repository: backend.repository, auth: backend.auth);
    if (upgradeConfig != null) {
      state.upgradeConfig = upgradeConfig;
      state.showUpgradeSheet = true;
    }

    // A still-valid session skips sign-in and lands on the role's home screen.
    final restored = backend.auth.currentUser;
    if (restored != null) {
      state.user = restored;
      state.role = restored.role.uiKey;
      state.screen = restored.homeScreen;
      unawaited(state.refreshStock());
      // A restored session never passes through _adoptSession, so this is the
      // only place a relaunch re-claims the device for its user.
      unawaited(state.syncPushToken());
    }

    state.addListener(_onStateChanged);
    _state = state;
    _booted = true;

    // Initialize Push Notifications
    unawaited(NotificationService.instance.initialize(
      onNotificationClick: (payload) {
        if (!mounted || _state == null) return;
        final st = _state!;
        if (st.user == null) return; // Ignore if not logged in
        
        // Go to notifications tab
        final prefix = st.role.substring(0, 1); // 'a', 'd', 'l'
        st.go('${prefix}Notif', asRoot: true);
      },
    ));

    _applyPending();
    if (mounted) setState(() {});
  }

  /// Replays a restored payload onto the live state. Runs after [_boot] so the
  /// session is known — a payload can only put the user back inside the app if
  /// the auth session survived too.
  void _applyPending() {
    final data = _pending;
    final state = _state;
    if (data == null || state == null) return;
    _pending = null;
    state.restoreFrom(data, signedIn: state.user != null);
  }

  void _onStateChanged() {
    // Keep the saved payload current. Written on every change, but it is a
    // few hundred bytes of JSON and only leaves the process when Android
    // actually checkpoints the Activity.
    final state = _state;
    if (state != null) {
      final encoded = jsonEncode(state.toRestorationMap());
      if (encoded != _session.value) _session.value = encoded;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _state?.removeListener(_onStateChanged);
    _state?.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null) return const LoadingScreen();
    // The whole app is one Navigator route, so without this every system back
    // press — and every iOS edge swipe — popped that route and quit the app,
    // discarding half-finished forms. Route the gesture into the app's own
    // stack instead, and only let it through once there is nothing left to pop.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (!state.handleSystemBack()) {
          SystemNavigator.pop();
        }
      },
      child: AppRouter(state: state),
    );
  }
}
