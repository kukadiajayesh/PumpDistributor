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
import 'screens/auth/lock_screen.dart';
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

class _AppRootState extends State<_AppRoot>
    with RestorationMixin, WidgetsBindingObserver {
  AppState? _state;

  /// The whole restorable slice, as JSON. One property rather than a dozen
  /// because it is written and read as a unit, and the payload is small.
  final RestorableString _session = RestorableString('');

  /// Set during [restoreState], consumed once [_boot] knows whether there is
  /// a session to restore into.
  Map<String, dynamic>? _pending;
  bool _booted = false;

  /// Whether a saved session was found, once the backend has said. Until
  /// then nobody is known to be signed in, so the dashboard skeleton is not
  /// shown — a signed-out user would see a dashboard flash before sign-in.
  bool _hasSession = false;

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
    WidgetsBinding.instance.addObserver(this);
    _boot();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    _state?.onLifecycle(lifecycle);
  }

  /// Connects to Supabase when it is configured, otherwise falls back to the
  /// in-memory demo data, then builds the app state around whichever it got.
  Future<void> _boot() async {
    final upgradeCheck = UpgradeService.checkForUpgrade();
    // Hold the loading skeleton briefly so it does not flash on a fast
    // connection — the one authentic place that screen belongs, per the
    // source design's own description of it.
    final skeletonHold = Future<void>.delayed(
      const Duration(milliseconds: 600),
    );

    final backend = await Backend.create();
    if (!mounted) return;
    // The skeleton is a dashboard, so it is only for a returning user. A
    // signed-out one goes straight to sign-in without waiting on it.
    if (backend.auth.currentUser != null) {
      setState(() => _hasSession = true);
      await skeletonHold;
    }

    final state = AppState(repository: backend.repository, auth: backend.auth);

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
      // Fingerprint unlock, when this user turned it on, covers the restored
      // session until the check passes. Awaited so the lock is up before the
      // first frame of the app, not a moment after it.
      await state.loadBiometricSetting(lockNow: true);
      if (!mounted) return;
    }

    state.addListener(_onStateChanged);
    _state = state;
    _booted = true;

    // Never awaited: the check goes over the network, and startup must not
    // wait on it. The sheet comes up whenever the answer arrives.
    unawaited(
      upgradeCheck.then((config) {
        if (config == null || !mounted) return;
        FocusManager.instance.primaryFocus?.unfocus();
        // Dialogs and pickers sit above the update sheet, so a required
        // update closes them rather than waiting behind them.
        if (config.forceUpdate) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
        state.offerUpgrade(config);
      }),
    );

    // Initialize Push Notifications
    unawaited(
      NotificationService.instance.initialize(
        onNotificationClick: (payload) {
          if (!mounted || _state == null) return;
          final st = _state!;
          if (st.user == null) return; // Ignore if not logged in

          // Open the screen the notification is about (its `route` is the
          // role-neutral link), else the notifications list.
          st.openNotificationLink(payload, fromPush: true);
        },
      ),
    );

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
    WidgetsBinding.instance.removeObserver(this);
    _state?.removeListener(_onStateChanged);
    _state?.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null) {
      // Before a session is known, the sign-in screen's own background: a
      // signed-out user then sees sign-in appear on it, with no dashboard
      // skeleton first.
      return _hasSession
          ? const LoadingScreen()
          : const ColoredBox(
              color: AppColors.forest,
              // Without a child the box collapses to nothing.
              child: SizedBox.expand(),
            );
    }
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
      child: Stack(
        children: [
          AppRouter(state: state),
          if (state.locked) Positioned.fill(child: LockScreen(state: state)),
        ],
      ),
    );
  }
}
