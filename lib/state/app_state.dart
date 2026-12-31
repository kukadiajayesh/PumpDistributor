import 'dart:async';
import 'dart:ui' show AppLifecycleState;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import '../models/app_user.dart';
import '../models/metrics.dart';
import '../models/notification_record.dart';
import '../models/organization.dart';
import '../models/product_type.dart';
import '../models/profile_view.dart';
import '../models/pump.dart';
import '../models/return_record.dart';
import '../models/sale_record.dart';
import '../models/stock.dart';
import '../models/trace.dart';
import '../models/transfer.dart';
import '../models/upgrade_config.dart';
import '../repositories/in_memory_pump_repository.dart';
import '../repositories/pump_repository.dart';
import '../services/biometric_service.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/upgrade_service.dart';
import '../util/dates.dart';
import '../util/debug_fill.dart';
import '../util/test_tools.dart';
import '../util/image_compress.dart';
import '../widgets/org_avatar.dart';

/// Which account sheet the profile screen has open, if any.
enum AccountSheet { name, company, password }

/// Which "send to" org picker sheet a transfer screen has open, if any.
enum OrgPickerTarget { distributor, dealer }

/// What an open [OrgPickerTarget] sheet's pick applies to — the shared org
/// picker is reused by both the transfer "send to" fields and the sales
/// filter's distributor/dealer fields, and [AppState.pickOrg] needs to know
/// which one to write back to.
enum OrgPickerPurpose { transferTarget, salesFilter }

/// Which sale-to-org form a range edit applies to.
enum SaleForm { admin, distributor }

/// One serial range being typed on a sale form. Mutable and identified by
/// [id] so each row keeps its own text fields across rebuilds.
class RangeDraft {
  RangeDraft({
    this.start = '',
    this.end = '',
    this.modelCode,
    this.replacement = false,
    this.replacesModel,
  }) : id = _nextId++;

  static int _nextId = 0;

  final int id;
  String start;
  String end;
  String? modelCode;

  /// Sent to replace faulty units the receiver returned.
  bool replacement;

  /// Product type of the faulty units this range clears ('' when they never
  /// had one). Fixed when the range is added from the owed panel.
  String? replacesModel;

  bool get isBlank => start.isEmpty && end.isEmpty;

  /// Units in the range, or 0 while it is incomplete or reversed.
  int get count {
    if (start.length != 8 || end.length != 8) return 0;
    final s = int.tryParse(start), e = int.tryParse(end);
    if (s == null || e == null || e < s) return 0;
    return e - s + 1;
  }

  Map<String, dynamic> toMap() => {
    'start': start,
    'end': end,
    'model': modelCode,
    'replacement': replacement,
    'replaces': replacesModel,
  };

  static RangeDraft fromMap(Map<String, dynamic> m) => RangeDraft(
    start: m['start'] as String? ?? '',
    end: m['end'] as String? ?? '',
    modelCode: m['model'] as String?,
    replacement: m['replacement'] as bool? ?? false,
    replacesModel: m['replaces'] as String?,
  );
}

/// `'Photo · N KB'` — shared display label for a locally-held transfer
/// invoice, before and after upload.
String _invoiceMetaLabel(Uint8List bytes) =>
    'Photo · ${(bytes.lengthInBytes / 1024).round()} KB';

/// Single flat app state + business logic, ported 1:1 from the prototype's
/// `class Component extends DCLogic { state = {...} ... }`. One instance is
/// created in `main.dart` and the whole screen tree listens to it — this
/// mirrors the prototype's own single-state-object, re-render-on-any-change
/// model instead of introducing per-feature state slices.
///
/// Data now comes from a [PumpRepository]. Both dependencies default to the
/// in-memory implementations, so `AppState()` still constructs a fully working
/// object with no backend — which is what the widget tests rely on.
class AppState extends ChangeNotifier {
  AppState({
    PumpRepository? repository,
    AuthService? auth,
    BiometricService? biometrics,
  }) : repository = repository ?? InMemoryPumpRepository(),
       auth = auth ?? InMemoryAuthService(),
       biometrics = biometrics ?? BiometricService() {
    // A mailed set-password link can land at any moment, including while the
    // app is sitting on the sign-in screen or already inside a session.
    // Subscribing here rather than in main.dart keeps the one piece of state
    // that reacts to it — the screen — with everything else that owns screens.
    _setupSub = this.auth.passwordSetupRequests.listen(_onPasswordSetup);

    // Profile pictures are fetched through the repository like every other
    // file, but shown by widgets that have no state of their own.
    AvatarImages.loader = _loadAvatar;

    // Warm everything the session can see straight away. Against the in-memory
    // repository this resolves in a microtask, so screens have real data by the
    // first frame; against Supabase the screens render their loading state
    // first and fill in as the queries land.
    unawaited(bootstrap());
  }

  final PumpRepository repository;
  final AuthService auth;
  final BiometricService biometrics;

  StreamSubscription<PasswordSetupRequest>? _setupSub;

  bool _disposed = false;

  /// [ChangeNotifier.notifyListeners] throws after disposal, and several loads
  /// are in flight at any time, so every async completion routes through here.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ---- session ----------------------------------------------------------
  AppUser? user;

  // ---- app upgrade ------------------------------------------------------------
  UpgradeConfig? upgradeConfig;
  bool showUpgradeSheet = false;

  /// Raises the update sheet. The check finishes some time after launch, over
  /// whatever screen the user has reached by then.
  void offerUpgrade(UpgradeConfig config) {
    upgradeConfig = config;
    showUpgradeSheet = true;
    _notify();
  }

  void closeUpgradeSheet() {
    if (upgradeConfig?.forceUpdate == true) return;
    if (upgradeConfig != null) {
      UpgradeService.ignoreUpgrade(upgradeConfig!.versionCode);
    }
    showUpgradeSheet = false;
    notifyListeners();
  }

  /// Organization every repository call is scoped to. Falls back to the demo
  /// dealer so the app is browsable before sign-in, as it was before.
  String get orgId => user?.orgId ?? DemoOrgs.dealer;

  // ---- navigation -----------------------------------------------------
  String screen = 'login';
  final List<String> history = [];

  /// Which way the last navigation went, so the router can animate the screen
  /// change in a direction that matches it: 1 deeper into a flow, -1 back out
  /// of one, 0 for a tab hop or a root swap (siblings, not a stack).
  ///
  /// Read once per navigation by the transition and otherwise inert — it is
  /// deliberately not restored, because a restored session arrives on its
  /// screen rather than travelling to it.
  int navDirection = 0;

  /// Which role's shell the app is in — drives the profile record shown on
  /// role-neutral screens (`sysProfile`) and the bottom tab bar on the
  /// screens that have one. Ported from the prototype's `role` state +
  /// `SECTION_ROLE(screen)`.
  String role = 'dealer';

  /// Role implied by a screen id: `a*` admin, `d*` distributor, `l*` dealer.
  /// Auth and `sys*` screens are role-neutral and keep the current role.
  static String? sectionRole(String screen) {
    if (screen.startsWith('sys')) return null;
    if (const ['login', 'forgot', 'sent', 'setPw'].contains(screen)) {
      return null;
    }
    switch (screen[0]) {
      case 'a':
        return 'admin';
      case 'd':
        return 'dist';
      case 'l':
        return 'dealer';
      default:
        return null;
    }
  }

  /// The screen each role's shell opens on. Used as the back-stack floor, so a
  /// dealer with nothing to pop lands on the dealer home rather than — as it
  /// did — the Admin dashboard.
  static String homeScreenFor(String role) => switch (role) {
    'admin' => 'aDash',
    'dist' => 'dDash',
    _ => 'lDash',
  };

  String get homeScreen => user == null ? 'login' : homeScreenFor(role);

  /// Bottom-tab destinations. Selecting one is a *root* navigation: Android
  /// treats tabs as siblings, not as a stack, so tab hops must not pile up
  /// entries the back button then has to walk through.
  static const rootScreens = {
    'login',
    // Reached by opening a link from an email, so there is never anything
    // behind it to go back to.
    'setPw',
    'aDash',
    'aTransfers',
    'aDist',
    'aReturns',
    'aSales',
    'dDash',
    'dStock',
    'dDealers',
    'dSales',
    'lDash',
    'lSales',
    'lStock',
    'lLookup',
  };

  /// Navigates to [next]. Pass [asRoot] for tab switches and post-sign-out
  /// jumps, which clear the back stack instead of extending it.
  void go(String next, {bool asRoot = false}) {
    _dismissSheets();
    if (asRoot || rootScreens.contains(next)) {
      navDirection = 0;
      history.clear();
    } else {
      navDirection = 1;
      history.add(screen);
      if (history.length > 12) history.removeAt(0);
    }
    screen = next;
    role = sectionRole(next) ?? role;
    _expireToast();
    notifyListeners();
    // Pull fresh data for whatever was just opened. Fire-and-forget: the
    // screen renders immediately from what is already cached.
    unawaited(_refreshFor(next));
  }

  /// Pops one entry. Also re-derives [role] from the screen being returned to,
  /// so a role-neutral detour (the shared notifications screen) cannot leave
  /// the app in the wrong shell.
  void back() {
    _dismissSheets();
    navDirection = -1;
    screen = history.isNotEmpty ? history.removeLast() : homeScreen;
    role = sectionRole(screen) ?? role;
    _expireToast();
    notifyListeners();
    unawaited(_refreshFor(screen));
  }

  /// Handles a hardware/system back press. Returns false to let the OS pop the
  /// app, which is only correct once the user is at the role's home screen.
  ///
  /// Wired up by the [PopScope] in `main.dart`; without it the single-route
  /// design meant every back press quit the app outright.
  bool handleSystemBack() {
    // A sheet is the topmost thing on screen, so it is what a back press
    // dismisses — not the screen underneath it.
    if (showUpgradeSheet) {
      if (upgradeConfig?.forceUpdate == true) {
        // Required update blocks backward navigation. Return false so the OS
        // can background/close the app instead.
        return false;
      }
      closeUpgradeSheet();
      return true;
    }
    if (accountSheet != null) {
      closeAccountSheet();
      return true;
    }
    if (manageOrg != null) {
      closeManage();
      return true;
    }
    // Setting a password is terminal: the session behind this screen is the
    // only thing that can put a password on the account, and the link that
    // opened it works once. Walking back to sign-in would spend it for nothing
    // — there is no password yet to sign in *with*. Let the OS background or
    // close the app instead, which loses nothing: the screen is restored on
    // the way back in.
    if (screen == 'setPw') return false;

    if (history.isNotEmpty) {
      back();
      return true;
    }
    final home = homeScreen;
    if (screen != home) {
      go(home, asRoot: true);
      return true;
    }
    return false;
  }

  // ---- auth -------------------------------------------------------------
  String email = '';
  String pw = '';
  String authErr = '';
  bool busy = false;

  // ---- fingerprint unlock --------------------------------------------------
  //
  // Once signed in, the user can have the app ask for a fingerprint (or face)
  // whenever it is reopened, instead of staying open to whoever picks the
  // phone up. The session itself is untouched; "Use password" signs out.

  /// The device can check a fingerprint or face (never on the web).
  bool bioAvailable = false;

  /// What this phone unlocks with, for the wording and the icon.
  UnlockMethod unlockMethod = UnlockMethod.fingerprint;

  /// Unlocking this way is turned on for this user on this device.
  bool bioOn = false;

  /// The app is covered by the lock screen until the check passes.
  bool locked = false;
  bool bioBusy = false;
  String bioErr = '';
  DateTime? _backgroundedAt;

  /// How long the app may sit in the background before it locks again.
  static const _relockAfter = Duration(seconds: 30);

  /// Reads the device's support and the user's setting. With [lockNow] (a
  /// restored session on launch) the lock screen goes up straight away.
  Future<void> loadBiometricSetting({bool lockNow = false}) async {
    final u = user;
    if (u == null) return;
    bioAvailable = await biometrics.isAvailable();
    if (bioAvailable) unlockMethod = await biometrics.method();
    bioOn = bioAvailable && await biometrics.isEnabledFor(u.id);
    if (_disposed || user?.id != u.id) return;
    if (lockNow && bioOn) {
      locked = true;
      _notify();
      // Returns with the lock up; the prompt runs on its own.
      unawaited(unlock());
    } else {
      _notify();
    }
  }

  Future<void> toggleBio() async {
    final u = user;
    if (u == null || !bioAvailable || bioBusy) return;
    if (bioOn) {
      bioOn = false;
      await biometrics.setEnabledFor(u.id, false);
      _notify();
      return;
    }
    // Turning it on proves the finger works first, so nobody locks
    // themselves behind a check they cannot pass.
    bioBusy = true;
    _notify();
    final ok = await biometrics.authenticate(
      'Confirm ${unlockMethod.phrase} to unlock the app with it',
    );
    if (_disposed) return;
    bioBusy = false;
    if (ok) {
      bioOn = true;
      await biometrics.setEnabledFor(u.id, true);
      flash('${unlockMethod.label} unlock is on');
    }
    _notify();
  }

  /// Shows the system fingerprint prompt and lifts the lock when it passes.
  Future<void> unlock() async {
    if (!locked || bioBusy) return;
    bioBusy = true;
    bioErr = '';
    _notify();
    final ok = await biometrics.authenticate('Unlock Vedarya');
    if (_disposed) return;
    bioBusy = false;
    if (ok) {
      locked = false;
    } else {
      bioErr =
          '${unlockMethod.label} not recognised. Try again or use your password.';
    }
    _notify();
  }

  /// The way out when the fingerprint will not do: sign in again.
  Future<void> unlockWithPassword() async {
    locked = false;
    bioErr = '';
    await signOut();
  }

  /// Called by the app root on lifecycle changes: locks again after the app
  /// has been in the background for a while.
  void onLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final since = _backgroundedAt;
      _backgroundedAt = null;
      if (since == null || !bioOn || user == null || locked) return;
      if (DateTime.now().difference(since) >= _relockAfter) {
        locked = true;
        _notify();
        unawaited(unlock());
      }
    }
  }

  // Editing either field clears the last sign-in error, so the red fields and
  // banner don't linger while the user is already correcting them.
  void setEmail(String v) {
    email = v;
    authErr = '';
    notifyListeners();
  }

  void setPw(String v) {
    pw = v;
    authErr = '';
    notifyListeners();
  }

  Future<void> doLogin() async {
    if (email.isEmpty || pw.isEmpty) {
      authErr = 'Enter both your email and password to continue.';
      _notify();
      return;
    }
    busy = true;
    authErr = '';
    _notify();

    try {
      final signedIn = await auth.signIn(email: email, password: pw);
      if (_disposed) return;
      _adoptSession(signedIn);
      busy = false;
      go(signedIn.homeScreen);
    } on AuthFailure catch (e) {
      busy = false;
      authErr = e.message;
      _notify();
    }
  }

  /// Applies a freshly signed-in user and reloads the data scoped to them.
  void _adoptSession(AppUser signedIn) {
    user = signedIn;
    role = signedIn.role.uiKey;
    // Selections belong to the previous session's data.
    selectedTransfer = null;
    selectedReturn = null;
    selectedOrg = null;
    selectedSale = null;

    unawaited(bootstrap());
    unawaited(syncPushToken());
    unawaited(loadBiometricSetting());
  }

  /// Clears the session and returns to sign-in (prototype's `signOut`).
  Future<void> signOut() async {
    // Started here, awaited at the bottom. The request has to leave while the
    // session is still valid — the server matches the row on `auth.uid()`, so
    // releasing after `auth.signOut()` would delete nothing — but awaiting it
    // here would push the whole teardown below past a microtask, and callers
    // rely on the session being cleared the moment this is called, not one
    // event loop turn later. An async function runs synchronously up to its
    // first await, so the call is already in flight by the next line.
    final released = _releasePushToken();
    _stopLiveUpdates();
    locked = false;
    bioOn = false;
    email = '';
    pw = '';
    authErr = '';
    user = null;
    // Drop anything still loading for the session being ended.
    _sessionSeq++;
    _stockSeq++;
    // Saves still in flight finish into a session that no longer exists
    // (they check _sessionSeq), so their busy flags are cleared here.
    saving = false;
    replacing = false;
    savingOrg = false;
    _serialCheckSeq++;
    _loadSeq++;
    stock = null;
    serialCheck = null;
    loadingStock = false;
    loading = false;
    metrics = const DashboardMetrics.empty();
    transfers = const [];
    returns = const [];
    mySales = const [];
    networkSales = const [];
    olderSalesFailed = false;
    distributors = const [];
    dealers = const [];
    notifications = const [];
    damagedHeld = const [];
    faultyPending = const [];
    replacementOptions = const [];
    selectedTransfer = null;
    selectedReturn = null;
    selectedSale = null;
    selectedOrg = null;
    selectedOrgRanges = const [];
    loadingOrgRanges = false;
    orgRangesError = '';
    myOrg = null;
    salesChart = const [];
    incomingTransfers = const [];
    faultyOwed = const [];
    replacementsReady = const [];
    replacementUnits = null;
    lastBatch = const [];
    // Half-finished forms hold the last user's customer details, uploaded
    // invoices and picked orgs. The next person to sign in on this device
    // must not see them, or submit them under their own org.
    _clearSaleForm();
    lastSale = null;
    lastReplace = null;
    rSerial = rReason = rNew = rErr = '';
    rTrace = rNewTrace = trace = null;
    lookup = '';
    _lookupSeq++;
    _replaceCheckSeq++;
    _rNewCheckSeq++;
    _resetReturnForm();
    tTo = tErr = tInvoiceErr = tInvoiceFilename = '';
    tRanges = [RangeDraft()];
    tInvoiceBytes = null;
    dtTo = dtErr = dtInvoiceErr = dtInvoiceFilename = '';
    dtRanges = [RangeDraft()];
    dtInvoiceBytes = null;
    ndName = ndMobile = ndPlace = ndGst = ndErr = ndEmail = '';
    ddName = ddMobile = ddPlace = ddGst = ddErr = ddEmail = '';
    // Any sheet left open (a half-typed password change, a filter) would
    // otherwise sit over the sign-in screen.
    accountSheet = null;
    anName = anErr = acName = acErr = '';
    cpCurrent = cpNew = cpConfirm = cpErr = '';
    orgPicker = null;
    transferFilterOpen = false;
    salesFilterOpen = false;
    _dismissSheets();
    // Onboarding leaves an email address on the state; it belongs to the
    // session that created it, not to whoever signs in next.
    orgDoneId = orgDoneName = orgDoneEmail = orgDoneNote = '';
    orgDoneSent = orgDoneSimulated = orgDoneIsDealer = false;
    // Half-typed credentials from a set-password screen, likewise.
    spPw = spConfirm = spErr = '';
    savingPassword = false;
    // Anything still on the stack belongs to the session being ended — leaving
    // it there let a back press re-enter the app with no user attached.
    history.clear();
    go('login', asRoot: true);
    await released;
    await auth.signOut();
  }

  // ---- push token lifecycle ------------------------------------------------
  //
  // This used to live at the tail of [bootstrap]'s `try`, after fourteen
  // awaited queries. Any one of them throwing jumped to the `catch` and the
  // device was never registered for the whole session — a dashboard that
  // failed to load also silently cost you every notification. It is its own
  // thing now, tied to the session rather than to a data load.

  StreamSubscription<String>? _tokenRefreshSub;

  /// The token currently registered, kept so sign-out can release exactly the
  /// row it claimed rather than trusting [NotificationService] to hand back
  /// the same value a second time.
  String? _pushToken;

  /// Claims this device for the signed-in user. Safe to call more than once —
  /// [signIn] and a restored session both route through here.
  Future<void> syncPushToken() async {
    if (user == null) return;

    // Asked only once someone is signed in, so the prompt never meets a user
    // who has not seen the app yet. Not awaited: the token does not need the
    // answer.
    unawaited(NotificationService.instance.requestPermission());

    // Fetched first: it waits for Firebase, which may still be starting up,
    // and the refresh stream below does nothing if opened before then.
    final token = await NotificationService.instance.getToken();
    if (_disposed || user == null) return;

    // FCM rotates tokens on restore, reinstall and long inactivity. Without
    // this the database keeps serving the dead one until the next sign-in.
    _tokenRefreshSub ??= NotificationService.instance.onTokenRefresh.listen((
      token,
    ) {
      if (_disposed || user == null) return;
      _pushToken = token;
      unawaited(repository.registerFcmToken(token));
    });

    if (token == null) return;
    _pushToken = token;
    await repository.registerFcmToken(token);
  }

  /// Hands the device back before the session ends, so the next person to sign
  /// in here does not inherit this organization's notifications.
  Future<void> _releasePushToken() async {
    final token = _pushToken;
    _pushToken = null;
    unawaited(_tokenRefreshSub?.cancel());
    _tokenRefreshSub = null;
    if (token == null) return;
    // Bounded, because signing out must not hang behind a slow network. If it
    // does time out the row survives until someone signs in on this device
    // again, since registering claims the token away from its previous owner.
    try {
      await repository
          .unregisterFcmToken(token)
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Best effort — there is no screen this belongs on, and the session is
      // ending either way.
    }
  }

  /// The organization the signed-in user acts for, once loaded.
  Organization? myOrg;

  /// Account record shown on the profile screen, built from the live session
  /// and metrics rather than a static table.
  ProfileView get profile =>
      ProfileView.from(user: user, org: myOrg, metrics: metrics);

  // ---- account sheets (profile screen) ------------------------------------
  //
  // One slot rather than three flags: they open from the same card, only ever
  // one at a time, and the router renders whichever is set.

  AccountSheet? accountSheet;

  /// Personal name.
  String anName = '', anErr = '';
  bool savingName = false;

  /// Company name.
  String acName = '', acErr = '';
  bool savingCompany = false;

  /// Password change.
  String cpCurrent = '', cpNew = '', cpConfirm = '', cpErr = '';
  bool savingChangePw = false;

  bool get busyOnAccountSheet => savingName || savingCompany || savingChangePw;

  void openEditName() {
    anName = user?.fullName ?? '';
    anErr = '';
    accountSheet = AccountSheet.name;
    _notify();
  }

  void openEditCompany() {
    acName = myOrg?.name ?? user?.orgName ?? '';
    acErr = '';
    accountSheet = AccountSheet.company;
    _notify();
  }

  void openChangePassword() {
    cpCurrent = cpNew = cpConfirm = cpErr = '';
    accountSheet = AccountSheet.password;
    _notify();
  }

  /// Refused mid-save so a half-written change cannot be dismissed out from
  /// under itself, matching how the org sheet guards its own close.
  void closeAccountSheet() {
    if (busyOnAccountSheet) return;
    accountSheet = null;
    anErr = acErr = cpErr = '';
    cpCurrent = cpNew = cpConfirm = '';
    _notify();
  }

  void setAnName(String v) {
    anName = v;
    notifyListeners();
  }

  void setAcName(String v) {
    acName = v;
    notifyListeners();
  }

  void setCpCurrent(String v) {
    cpCurrent = v;
    notifyListeners();
  }

  void setCpNew(String v) {
    cpNew = v;
    notifyListeners();
  }

  void setCpConfirm(String v) {
    cpConfirm = v;
    notifyListeners();
  }

  Future<void> saveDisplayName() async {
    if (savingName) return;
    if (anName.trim().isEmpty) {
      anErr = 'Enter your name.';
      _notify();
      return;
    }

    anErr = '';
    savingName = true;
    _notify();

    try {
      final updated = await auth.updateDisplayName(anName);
      if (_disposed) return;
      user = updated;
      savingName = false;
      accountSheet = null;
      flash('Name updated');
      _notify();
    } on AuthFailure catch (e) {
      if (_disposed) return;
      savingName = false;
      anErr = e.message;
      _notify();
    }
  }

  // ---- profile picture -------------------------------------------------------

  bool savingAvatar = false;

  Future<Uint8List?> _loadAvatar(String path) async {
    try {
      return await repository.downloadFile(path);
    } on RepositoryException {
      return null;
    }
  }

  /// Picks, crops (square) and uploads a new picture for the signed-in
  /// account, then saves it on its organization — which is what every list
  /// and header reads, so it shows up everywhere that account appears.
  Future<void> changeAvatar(ImageSource source) async {
    // The id rather than [myOrg], as in [saveCompanyName].
    if (user == null || savingAvatar) return;
    final org = orgId;
    try {
      final picked = await _pickAndCompress(
        source,
        title: 'Crop photo',
        square: true,
      );
      if (picked == null || _disposed) return;
      savingAvatar = true;
      _notify();
      final path = await repository.uploadFile(
        orgId: org,
        kind: 'avatars',
        bytes: picked.bytes,
        filename: picked.filename,
      );
      final updated = await repository.updateOrganization(
        orgId: org,
        avatarPath: path,
      );
      if (_disposed) return;
      myOrg = updated;
      flash('Profile picture updated');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      flash(e.message);
    } catch (e) {
      if (_disposed) return;
      flash(
        _photoError(e, fallback: "Couldn't update the picture. Try again."),
        duration: const Duration(seconds: 4),
      );
    } finally {
      if (!_disposed) {
        savingAvatar = false;
        _notify();
      }
    }
  }

  Future<void> removeAvatar() async {
    final org = myOrg;
    if (org == null || savingAvatar || org.avatarPath == null) return;
    savingAvatar = true;
    _notify();
    try {
      myOrg = await repository.updateOrganization(
        orgId: org.id,
        avatarPath: '',
      );
      flash('Profile picture removed');
    } on RepositoryException catch (e) {
      flash(e.message);
    } finally {
      if (!_disposed) {
        savingAvatar = false;
        _notify();
      }
    }
  }

  Future<void> saveCompanyName() async {
    // By the signed-in org's id, not [myOrg]: that is null until the first
    // load succeeds, and Save would do nothing without saying why.
    if (savingCompany || user == null) return;
    if (acName.trim().isEmpty) {
      acErr = 'Enter a company name.';
      _notify();
      return;
    }

    acErr = '';
    savingCompany = true;
    _notify();

    try {
      final updated = await repository.updateOrganization(
        orgId: orgId,
        name: acName,
      );
      if (_disposed) return;
      myOrg = updated;
      savingCompany = false;
      accountSheet = null;
      // The signed-in user carries its own copy of the org name, and the header
      // reads from that whenever no personal name is set.
      final u = user;
      if (u != null) user = u.copyWith(orgName: updated.name);
      flash('Company name updated');
      _notify();
    } on RepositoryException catch (e) {
      if (_disposed) return;
      savingCompany = false;
      acErr = e.message;
      _notify();
    } catch (_) {
      // No connection, for one. Without this the button stays on "Saving…".
      if (_disposed) return;
      savingCompany = false;
      acErr =
          "Couldn't save the company name. Check your connection and try "
          'again.';
      _notify();
    }
  }

  Future<void> submitChangePassword() async {
    if (savingChangePw) return;
    if (cpCurrent.isEmpty) {
      cpErr = 'Enter your current password.';
      _notify();
      return;
    }
    // Same two rules, same wording as the mailed-link flow in
    // [submitNewPassword] — one way for a password to be wrong, not two.
    if (cpNew.length < minPasswordLength) {
      cpErr = 'Use at least $minPasswordLength characters.';
      _notify();
      return;
    }
    if (cpNew != cpConfirm) {
      cpErr = 'Both passwords must match.';
      _notify();
      return;
    }
    if (cpNew == cpCurrent) {
      cpErr = 'That is already your password.';
      _notify();
      return;
    }

    cpErr = '';
    savingChangePw = true;
    _notify();

    try {
      await auth.changePassword(current: cpCurrent, next: cpNew);
      if (_disposed) return;
      savingChangePw = false;
      accountSheet = null;
      cpCurrent = cpNew = cpConfirm = '';
      flash('Password changed');
      _notify();
    } on AuthFailure catch (e) {
      if (_disposed) return;
      savingChangePw = false;
      cpErr = e.message;
      _notify();
    }
  }

  void fillDemo(String demoEmail) {
    email = demoEmail;
    pw = 'pump1234';
    authErr = '';
    notifyListeners();
  }

  // ---- forgot password ----------------------------------------------------
  String fpEmail = '';
  String fpErr = '';
  String fpSent = '';
  bool sendingReset = false;

  void setFpEmail(String v) {
    fpEmail = v;
    notifyListeners();
  }

  /// Mails a set-password link to [fpEmail].
  ///
  /// Reaches the "check your email" screen whenever the *request* got out,
  /// which is not the same as the address having an account — the backend
  /// answers identically either way, on purpose, so that this screen cannot be
  /// used to find out which addresses are registered. Only a failure to send
  /// the request at all is reported.
  Future<void> sendReset() async {
    final v = fpEmail.trim();
    if (!isValidEmail(v)) {
      fpErr = 'Enter the email address registered to your account.';
      _notify();
      return;
    }
    if (sendingReset) return;

    fpErr = '';
    sendingReset = true;
    _notify();

    try {
      await auth.sendPasswordReset(v);
      if (_disposed) return;
      sendingReset = false;
      fpSent = v;
      go('sent');
    } on AuthFailure catch (e) {
      if (_disposed) return;
      sendingReset = false;
      fpErr = e.message;
      _notify();
    }
  }

  String get fpEmailShown => fpSent.isNotEmpty ? fpSent : 'dealer@saipump.in';

  // ---- set password (from a mailed link) ----------------------------------
  //
  // One screen behind both entry points. A first-time invite and a password
  // reset arrive by the same mechanism and differ only in wording, which is
  // what [spIsInvite] carries.

  String spPw = '';
  String spConfirm = '';
  String spErr = '';
  bool savingPassword = false;
  bool spIsInvite = true;

  /// Shortest password accepted. Supabase enforces its own project-level
  /// policy server-side as well; this is here so the common case is caught
  /// before a round-trip.
  static const minPasswordLength = 8;

  void setSpPw(String v) {
    spPw = v;
    notifyListeners();
  }

  void setSpConfirm(String v) {
    spConfirm = v;
    notifyListeners();
  }

  /// A verified link has opened a session with no password on it, or failed to.
  void _onPasswordSetup(PasswordSetupRequest request) {
    // Cancelling the subscription in [dispose] does not un-queue an event that
    // was already delivered, and everything below notifies.
    if (_disposed) return;

    spPw = spConfirm = '';
    savingPassword = false;

    if (!request.isReady) {
      // Land on sign-in rather than a set-password screen that cannot work,
      // and say why on the way past. `flash` before `go` — the toast is
      // written to survive exactly one navigation.
      spErr = '';
      flash(request.failure!, duration: const Duration(seconds: 8));
      go('login', asRoot: true);
      return;
    }

    spErr = '';
    spIsInvite = request.isInvite;
    go('setPw', asRoot: true);
  }

  Future<void> submitNewPassword() async {
    if (spPw.length < minPasswordLength) {
      spErr = 'Use at least $minPasswordLength characters.';
      _notify();
      return;
    }
    if (spPw != spConfirm) {
      spErr = 'Both passwords must match.';
      _notify();
      return;
    }
    if (savingPassword) return;

    spErr = '';
    savingPassword = true;
    _notify();

    try {
      final signedIn = await auth.setPassword(spPw);
      if (_disposed) return;
      _adoptSession(signedIn);
      savingPassword = false;
      spPw = spConfirm = '';
      flash('Password set. You are signed in.');
      go(signedIn.homeScreen, asRoot: true);
    } on AuthFailure catch (e) {
      if (_disposed) return;
      savingPassword = false;
      spErr = e.message;
      _notify();
    }
  }

  // ---- search / toast -----------------------------------------------------
  String q = '';
  String toast = '';
  Timer? _toastTimer;

  void setQ(String v) {
    q = v;
    notifyListeners();
  }

  /// Free-text filters for the search fields on the list screens. Applied
  /// client-side over the already-loaded page, which is what the search field
  /// implies — it narrows what is on screen rather than re-querying.
  List<OrgSummary> get distributorsFiltered => _filterOrgs(distributors);
  List<OrgSummary> get dealersFiltered => _filterOrgs(dealers);

  List<OrgSummary> _filterOrgs(List<OrgSummary> source) {
    final needle = q.trim().toLowerCase();
    if (needle.isEmpty) return source;
    return source
        .where(
          (o) =>
              o.name.toLowerCase().contains(needle) ||
              o.id.toLowerCase().contains(needle) ||
              o.place.toLowerCase().contains(needle) ||
              (o.org.gst ?? '').toLowerCase().contains(needle),
        )
        .toList();
  }

  List<SaleRecord> get networkSalesFiltered =>
      _applySalesFilters(_filterSales(networkSales));
  List<SaleRecord> get mySalesFiltered =>
      _applySalesFilters(_filterSales(mySales));

  /// The admin sales chart, rebucketed from [networkSalesFiltered] so it
  /// tracks the search box and the sales filter sheet instead of always
  /// showing the whole network's last six months. Mirrors the bucketing
  /// [PumpRepository.salesByMonth] does server-side, just over the
  /// already-filtered list.
  List<MonthlySales> get salesChartFiltered {
    // Nothing narrowed: the server's own totals, right even while the list
    // is still loading its older pages.
    if (q.trim().isEmpty && !salesFiltersActive) return salesChart;
    final now = DateTime.now();
    final source = networkSalesFiltered;
    final series = <MonthlySales>[];
    for (var back = 5; back >= 0; back--) {
      final start = DateTime(now.year, now.month - back);
      final end = DateTime(start.year, start.month + 1);
      final count = source
          .where((s) => !s.soldOn.isBefore(start) && s.soldOn.isBefore(end))
          .length;
      series.add(
        MonthlySales(
          month: formatShortDate(start).split(' ').first,
          value: count,
          isCurrent: back == 0,
        ),
      );
    }
    return series;
  }

  List<SaleRecord> _filterSales(List<SaleRecord> source) {
    final needle = q.trim().toLowerCase();
    if (needle.isEmpty) return source;
    return source
        .where(
          (s) =>
              s.serial.contains(needle) ||
              s.farmerName.toLowerCase().contains(needle) ||
              s.farmerMobile
                  .replaceAll(' ', '')
                  .contains(needle.replaceAll(' ', '')) ||
              (s.dealerName ?? '').toLowerCase().contains(needle),
        )
        .toList();
  }

  // ---- loading sales --------------------------------------------------------
  // The home screens only need the latest sales, but the sales lists are
  // searched, filtered and charted on the device, so those load every page.

  static const _salesPage = 500;
  static const _salesListScreens = {'aSales', 'lSales'};

  /// Older sales are still on their way, so a search that finds nothing yet
  /// has not failed.
  bool loadingAllSales = false;

  /// A sales list is showing, or is what a back press returns to.
  bool get _salesListOpen =>
      _salesListScreens.contains(screen) ||
      history.any(_salesListScreens.contains);

  /// The last full load failed, so the list may be missing older sales.
  bool olderSalesFailed = false;

  Future<void>? _salesLoad;
  bool _salesLoadAgain = false;

  /// Loads every sale the open sales list covers. Kept out of [bootstrap] so
  /// that stock and notifications never wait for it. Asking again while a
  /// load is running queues one more after it instead of starting over, or a
  /// steady stream of live updates would never let one finish.
  Future<void> loadAllSales() {
    final running = _salesLoad;
    if (running != null) {
      _salesLoadAgain = true;
      return running;
    }
    return _salesLoad = _runSalesLoad().whenComplete(() => _salesLoad = null);
  }

  Future<void> _runSalesLoad() async {
    do {
      _salesLoadAgain = false;
      final session = _sessionSeq;
      final org = orgId;
      final forAdmin = orgRole == OrgRole.admin;
      loadingAllSales = true;
      _notify();
      try {
        final rows = await _allSalesPages(
          (limit, offset) => forAdmin
              ? repository.networkSales(
                  orgId: org,
                  role: OrgRole.admin,
                  limit: limit,
                  offset: offset,
                )
              : repository.salesFor(org, limit: limit, offset: offset),
        );
        if (_disposed) return;
        // A load asked for by someone who has since signed out is dropped.
        if (session == _sessionSeq) {
          olderSalesFailed = false;
          if (forAdmin) {
            networkSales = rows;
          } else {
            mySales = rows;
          }
        }
      } catch (_) {
        // Any failure, offline included: what is on screen stays, and the
        // list says it is incomplete.
        if (_disposed) return;
        if (session == _sessionSeq) olderSalesFailed = true;
      }
    } while (_salesLoadAgain && user != null && _salesListOpen);
    loadingAllSales = false;
    _notify();
  }

  Future<List<SaleRecord>> _allSalesPages(
    Future<List<SaleRecord>> Function(int limit, int offset) fetch,
  ) async {
    final rows = <SaleRecord>[];
    // A sale recorded while paging shifts every row down by one, which would
    // repeat the last one at the top of the next page.
    final seen = <String>{};
    var offset = 0;
    while (true) {
      final page = await fetch(_salesPage, offset);
      rows.addAll(page.where((s) => seen.add(s.id)));
      if (page.length < _salesPage) return rows;
      offset += page.length;
    }
  }

  // ---- sales list filters (admin / distributor / dealer) --------------------
  // Shared across every sales screen — which sections actually show in
  // `SalesFilterSheet` depends on `orgRole` (a dealer only ever sees their
  // own sales, so there's no dealer/distributor picker for them), but the
  // underlying state and filtering logic is the same for all three.
  //
  // Edits inside the sheet only touch the `...Draft` fields below — the
  // applied fields (and the list they filter) don't move until `Done` calls
  // [applySalesFilter]. Dismissing the sheet any other way (scrim tap, back
  // press) just closes it and leaves the draft to be discarded: the next
  // [openSalesFilter] re-seeds the draft from what's actually applied.
  bool salesFilterOpen = false;
  DateTime? salesFilterFrom;
  DateTime? salesFilterTo;

  /// At most one dealer / distributor at a time — picked from the searchable
  /// [OrgPickerSheet] rather than an inline multi-select list.
  String? salesFilterDealerId;
  String? salesFilterDistributorId;

  DateTime? salesFilterDraftFrom;
  DateTime? salesFilterDraftTo;
  String? salesFilterDraftDealerId;
  String? salesFilterDraftDistributorId;

  void openSalesFilter() {
    salesFilterDraftFrom = salesFilterFrom;
    salesFilterDraftTo = salesFilterTo;
    salesFilterDraftDealerId = salesFilterDealerId;
    salesFilterDraftDistributorId = salesFilterDistributorId;
    salesFilterOpen = true;
    notifyListeners();
  }

  void closeSalesFilter() {
    salesFilterOpen = false;
    notifyListeners();
  }

  /// Commits the sheet's draft as the active filter and closes it — what
  /// `Done` does. Everything picked before this point only affected the
  /// sheet's own fields.
  void applySalesFilter() {
    salesFilterFrom = salesFilterDraftFrom;
    salesFilterTo = salesFilterDraftTo;
    salesFilterDealerId = salesFilterDraftDealerId;
    salesFilterDistributorId = salesFilterDraftDistributorId;
    salesFilterOpen = false;
    notifyListeners();
  }

  void setSalesFilterDraftFrom(DateTime? v) {
    salesFilterDraftFrom = v;
    notifyListeners();
  }

  void setSalesFilterDraftTo(DateTime? v) {
    salesFilterDraftTo = v;
    notifyListeners();
  }

  void setSalesFilterDraftDealer(String? id) {
    salesFilterDraftDealerId = id;
    notifyListeners();
  }

  void setSalesFilterDraftDistributor(String? id) {
    salesFilterDraftDistributorId = id;
    notifyListeners();
  }

  /// Resets the sheet's own fields — still only takes effect once `Done` is
  /// pressed, same as any other edit inside it.
  void clearSalesFilters() {
    salesFilterDraftFrom = null;
    salesFilterDraftTo = null;
    salesFilterDraftDealerId = null;
    salesFilterDraftDistributorId = null;
    notifyListeners();
  }

  bool get salesFiltersActive =>
      salesFilterFrom != null ||
      salesFilterTo != null ||
      salesFilterDealerId != null ||
      salesFilterDistributorId != null;

  bool get salesFilterDraftActive =>
      salesFilterDraftFrom != null ||
      salesFilterDraftTo != null ||
      salesFilterDraftDealerId != null ||
      salesFilterDraftDistributorId != null;

  /// The sheet's currently-picked dealer/distributor, resolved for its
  /// picker fields — reflects the draft, not what's applied yet.
  OrgSummary? get salesFilterDealerOrg =>
      dealers.where((o) => o.id == salesFilterDraftDealerId).firstOrNull;

  OrgSummary? get salesFilterDistributorOrg => distributors
      .where((o) => o.id == salesFilterDraftDistributorId)
      .firstOrNull;

  /// The distributor a dealer reports to, resolved via the loaded directory
  /// — a sale only carries `dealerOrgId`, not its distributor.
  String? _distributorOf(String dealerOrgId) {
    for (final d in dealers) {
      if (d.id == dealerOrgId) return d.org.parentId;
    }
    return null;
  }

  List<SaleRecord> _applySalesFilters(List<SaleRecord> source) {
    if (!salesFiltersActive) return source;
    return source.where((s) {
      if (salesFilterFrom != null) {
        final from = DateTime(
          salesFilterFrom!.year,
          salesFilterFrom!.month,
          salesFilterFrom!.day,
        );
        final sold = DateTime(s.soldOn.year, s.soldOn.month, s.soldOn.day);
        if (sold.isBefore(from)) return false;
      }
      if (salesFilterTo != null) {
        final to = DateTime(
          salesFilterTo!.year,
          salesFilterTo!.month,
          salesFilterTo!.day,
        );
        final sold = DateTime(s.soldOn.year, s.soldOn.month, s.soldOn.day);
        if (sold.isAfter(to)) return false;
      }
      if (salesFilterDealerId != null && s.dealerOrgId != salesFilterDealerId) {
        return false;
      }
      if (salesFilterDistributorId != null &&
          _distributorOf(s.dealerOrgId) != salesFilterDistributorId) {
        return false;
      }
      return true;
    }).toList();
  }

  /// A flash survives exactly one navigation, then the next one clears it.
  ///
  /// Every success message is raised immediately before a `go()` to the list
  /// the record landed in ("distributor added" → the directory). Clearing the
  /// toast on *every* navigation, as this used to, destroyed those messages
  /// before a single frame could show them.
  bool _toastSurvivesNav = false;

  void _expireToast() {
    if (_toastSurvivesNav) {
      _toastSurvivesNav = false;
      return;
    }
    toast = '';
  }

  /// Shows [msg] as a toast. Pass a longer [duration] for a message the user
  /// needs time to read, such as why a mailed link did not work.
  void flash(
    String msg, {
    Duration duration = const Duration(milliseconds: 2600),
  }) {
    toast = msg;
    _toastSurvivesNav = true;
    notifyListeners();
    _toastTimer?.cancel();
    _toastTimer = Timer(duration, () {
      toast = '';
      _toastSurvivesNav = false;
      _notify();
    });
  }

  // ---- admin: new distributor ----------------------------------------------
  String ndName = '', ndMobile = '', ndPlace = '', ndGst = '', ndErr = '';
  String ndEmail = '';

  void setNdName(String v) {
    ndName = v;
    notifyListeners();
  }

  void setNdMobile(String v) {
    ndMobile = v;
    notifyListeners();
  }

  void setNdEmail(String v) {
    ndEmail = v;
    notifyListeners();
  }

  void setNdPlace(String v) {
    ndPlace = v;
    notifyListeners();
  }

  void setNdGst(String v) {
    ndGst = v;
    notifyListeners();
  }

  /// Exactly ten digits, however the user chose to space them. The old pattern
  /// (`^[0-9 ]{10,12}$`) counted spaces towards the length, so it accepted both
  /// a 12-digit number and an 8-digit one padded out with spaces — while every
  /// error message promised "10-digit".
  static final _mobileDigitsRe = RegExp(r'^[0-9]{10}$');
  static final _spaceRe = RegExp(r'\s+');

  static bool isValidMobile(String v) =>
      _mobileDigitsRe.hasMatch(v.replaceAll(_spaceRe, ''));

  /// Rejects the obvious non-addresses. Deliberately permissive beyond that —
  /// the authoritative check is the delivery attempt, not a regex.
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s.]+\.[^@\s]+$');

  static bool isValidEmail(String v) => _emailRe.hasMatch(v.trim());

  /// An 8-digit serial. Length alone was checked before, so a pasted serial
  /// containing a letter reached `int.parse` and threw an uncaught
  /// FormatException that took the app down.
  static final _serialRe = RegExp(r'^[0-9]{8}$');

  static bool isValidSerial(String v) => _serialRe.hasMatch(v.trim());

  bool savingOrg = false;

  Future<void> saveDist() async {
    if (savingOrg) return;
    if (ndName.isEmpty || ndPlace.isEmpty) {
      ndErr = 'Business name and place are required.';
      _notify();
      return;
    }
    if (!isValidMobile(ndMobile)) {
      ndErr =
          'Enter a valid 10-digit mobile number — it becomes their login contact.';
      _notify();
      return;
    }
    if (!isValidEmail(ndEmail)) {
      ndErr = 'Enter a valid email — the link to set a password goes there.';
      _notify();
      return;
    }
    ndErr = '';
    savingOrg = true;
    _notify();
    final session = _sessionSeq;

    try {
      final created = await repository.createOrganization(
        type: OrgRole.distributor,
        name: ndName,
        place: ndPlace,
        mobile: ndMobile,
        email: ndEmail,
        gst: ndGst.isEmpty ? null : ndGst,
      );
      if (_disposed) return;
      // The org exists now. A failed list reload must not show the form's
      // error and invite a retry that would try to create it twice.
      try {
        distributors = await repository.directory(OrgRole.distributor);
      } on RepositoryException {
        // The directory screen reloads on its next visit.
      }
      if (_disposed || session != _sessionSeq) return;
      savingOrg = false;
      ndName = ndMobile = ndEmail = ndPlace = ndGst = '';
      _showOrgCreated(created, backScreen: 'aDist');
    } on RepositoryException catch (e) {
      if (_disposed || session != _sessionSeq) return;
      savingOrg = false;
      ndErr = e.message;
      _notify();
    }
  }

  bool get ndMobileError => ndErr.isNotEmpty && !isValidMobile(ndMobile);

  bool get ndEmailError => ndErr.isNotEmpty && !isValidEmail(ndEmail);

  /// Fills the new-distributor form with sample data. No-op unless test
  /// tools are enabled ([kTestTools]), so a stray call can never seed a real organisation.
  void fillDemoDistributor() {
    if (!kTestTools) return;
    final sample = randomDistributorSample();
    ndName = sample.name;
    ndMobile = sample.mobile;
    ndEmail = sample.email;
    ndPlace = sample.place;
    ndGst = sample.gst;
    ndErr = '';
    _notify();
  }

  // ---- shared: organization created confirmation ---------------------------
  //
  // Filled in by [saveDist] / [saveDealer] and read by the confirmation screen
  // (`aDistDone` / `dDealerDone`). Held on the state rather than passed as
  // route arguments because navigation here is a screen id and nothing else.

  String orgDoneId = '', orgDoneName = '', orgDoneEmail = '', orgDoneNote = '';
  bool orgDoneIsDealer = false;
  bool orgDoneSent = false;
  bool orgDoneSimulated = false;

  /// Where the done screen's primary button returns to.
  String orgDoneBack = 'aDist';

  void _showOrgCreated(OrgCreation created, {required String backScreen}) {
    orgDoneId = created.org.id;
    orgDoneName = created.org.name;
    orgDoneEmail = created.email;
    orgDoneSent = created.inviteSent;
    orgDoneNote = created.note ?? '';
    orgDoneSimulated = created.simulated;
    orgDoneIsDealer = created.org.role == OrgRole.dealer;
    orgDoneBack = backScreen;
    go(orgDoneIsDealer ? 'dDealerDone' : 'aDistDone');
  }

  /// True once a create has populated the confirmation fields. The done screens
  /// are not root screens, so a restored session can land on one with nothing
  /// behind it — [_resolveRestoredSelection] uses this to bounce back to the
  /// list rather than render a card full of blanks.
  bool get hasOrgCreated => orgDoneId.isNotEmpty;

  // ---- org picker sheet (used by the transfer screens and sales filter) ----
  // Tapping the "send to" field — or the sales filter's distributor/dealer
  // field — opens a full-list, searchable sheet rather than filtering inline
  // on the page — the directory can be much longer than fits comfortably in
  // a page-level picker. Picking a row both applies the selection and closes
  // the sheet. [orgPickerPurpose] is what tells [pickOrg] which fields to
  // write the pick back to.
  OrgPickerTarget? orgPicker;
  OrgPickerPurpose orgPickerPurpose = OrgPickerPurpose.transferTarget;
  String orgPickerQuery = '';

  void openDistributorPicker() {
    orgPicker = OrgPickerTarget.distributor;
    orgPickerPurpose = OrgPickerPurpose.transferTarget;
    orgPickerQuery = '';
    notifyListeners();
  }

  void openDealerPicker() {
    orgPicker = OrgPickerTarget.dealer;
    orgPickerPurpose = OrgPickerPurpose.transferTarget;
    orgPickerQuery = '';
    notifyListeners();
  }

  void openSalesFilterDistributorPicker() {
    orgPicker = OrgPickerTarget.distributor;
    orgPickerPurpose = OrgPickerPurpose.salesFilter;
    orgPickerQuery = '';
    notifyListeners();
  }

  void openSalesFilterDealerPicker() {
    orgPicker = OrgPickerTarget.dealer;
    orgPickerPurpose = OrgPickerPurpose.salesFilter;
    orgPickerQuery = '';
    notifyListeners();
  }

  void closeOrgPicker() {
    orgPicker = null;
    notifyListeners();
  }

  void setOrgPickerQuery(String v) {
    orgPickerQuery = v;
    notifyListeners();
  }

  void pickOrg(String id) {
    switch (orgPickerPurpose) {
      case OrgPickerPurpose.transferTarget:
        switch (orgPicker) {
          case OrgPickerTarget.distributor:
            if (id != tTo) _dropReplacementRanges(SaleForm.admin);
            tTo = id;
            tErr = '';
          case OrgPickerTarget.dealer:
            if (id != dtTo) _dropReplacementRanges(SaleForm.distributor);
            dtTo = id;
            dtErr = '';
          case null:
            break;
        }
      case OrgPickerPurpose.salesFilter:
        // A dealer implies its distributor, so the two pickers are mutually
        // exclusive — picking one clears the other rather than narrowing to
        // an intersection that may match nothing.
        switch (orgPicker) {
          case OrgPickerTarget.distributor:
            salesFilterDraftDistributorId = id;
            salesFilterDraftDealerId = null;
          case OrgPickerTarget.dealer:
            salesFilterDraftDealerId = id;
            salesFilterDraftDistributorId = null;
          case null:
            break;
        }
    }
    orgPicker = null;
    notifyListeners();
  }

  /// Ranks orgs by how often this account has sent to them (via [transfers]),
  /// most-used first — the picker sheet's default, unfiltered ordering.
  List<OrgSummary> _rankedByRecentTransfers(List<OrgSummary> orgs) {
    final counts = <String, int>{};
    for (final t in transfers) {
      counts[t.toOrgId] = (counts[t.toOrgId] ?? 0) + 1;
    }
    final ranked = [...orgs]
      ..sort((a, b) {
        final byFrequency = (counts[b.id] ?? 0).compareTo(counts[a.id] ?? 0);
        return byFrequency != 0 ? byFrequency : a.name.compareTo(b.name);
      });
    return ranked;
  }

  /// Orgs listed in the open picker sheet: most-used first with no search
  /// text, narrowed to name matches once the user types.
  List<OrgSummary> get orgPickerResults {
    final source = orgPicker == OrgPickerTarget.dealer ? dealers : distributors;
    final needle = orgPickerQuery.trim().toLowerCase();
    if (needle.isEmpty) return _rankedByRecentTransfers(source);
    return source.where((o) => o.name.toLowerCase().contains(needle)).toList();
  }

  // ---- admin: transfer list filters -----------------------------------------
  // Applied against the already-loaded `transfers` batch — there's no
  // pagination anywhere in the app yet, so this narrows within the most
  // recent load rather than re-querying the backend.
  //
  // Same draft/apply split as the sales filter above: the sheet only edits
  // the `...Draft` fields, and the applied fields (what `transfersFiltered`
  // actually reads) only move once `Done` calls [applyTransferFilter].
  bool transferFilterOpen = false;
  DateTime? transferFilterFrom;
  DateTime? transferFilterTo;
  Set<String> transferFilterOrgIds = {};
  String transferFilterSerialStart = '';
  String transferFilterSerialEnd = '';

  DateTime? transferFilterDraftFrom;
  DateTime? transferFilterDraftTo;
  Set<String> transferFilterDraftOrgIds = {};
  String transferFilterDraftSerialStart = '';
  String transferFilterDraftSerialEnd = '';

  void openTransferFilter() {
    transferFilterDraftFrom = transferFilterFrom;
    transferFilterDraftTo = transferFilterTo;
    transferFilterDraftOrgIds = {...transferFilterOrgIds};
    transferFilterDraftSerialStart = transferFilterSerialStart;
    transferFilterDraftSerialEnd = transferFilterSerialEnd;
    transferFilterOpen = true;
    notifyListeners();
  }

  void closeTransferFilter() {
    transferFilterOpen = false;
    notifyListeners();
  }

  /// Commits the sheet's draft as the active filter and closes it — what
  /// `Done` does.
  void applyTransferFilter() {
    transferFilterFrom = transferFilterDraftFrom;
    transferFilterTo = transferFilterDraftTo;
    transferFilterOrgIds = {...transferFilterDraftOrgIds};
    transferFilterSerialStart = transferFilterDraftSerialStart;
    transferFilterSerialEnd = transferFilterDraftSerialEnd;
    transferFilterOpen = false;
    notifyListeners();
  }

  void setTransferFilterDraftFrom(DateTime? v) {
    transferFilterDraftFrom = v;
    notifyListeners();
  }

  void setTransferFilterDraftTo(DateTime? v) {
    transferFilterDraftTo = v;
    notifyListeners();
  }

  void toggleTransferFilterDraftOrg(String id) {
    if (!transferFilterDraftOrgIds.add(id)) {
      transferFilterDraftOrgIds.remove(id);
    }
    notifyListeners();
  }

  void setTransferFilterDraftSerialStart(String v) {
    transferFilterDraftSerialStart = v;
    notifyListeners();
  }

  void setTransferFilterDraftSerialEnd(String v) {
    transferFilterDraftSerialEnd = v;
    notifyListeners();
  }

  /// Resets the sheet's own fields — still only takes effect once `Done` is
  /// pressed, same as any other edit inside it.
  void clearTransferFilters() {
    transferFilterDraftFrom = null;
    transferFilterDraftTo = null;
    transferFilterDraftOrgIds = {};
    transferFilterDraftSerialStart = '';
    transferFilterDraftSerialEnd = '';
    notifyListeners();
  }

  bool get transferFiltersActive =>
      transferFilterFrom != null ||
      transferFilterTo != null ||
      transferFilterOrgIds.isNotEmpty ||
      transferFilterSerialStart.isNotEmpty ||
      transferFilterSerialEnd.isNotEmpty;

  bool get transferFilterDraftActive =>
      transferFilterDraftFrom != null ||
      transferFilterDraftTo != null ||
      transferFilterDraftOrgIds.isNotEmpty ||
      transferFilterDraftSerialStart.isNotEmpty ||
      transferFilterDraftSerialEnd.isNotEmpty;

  /// `transfers`, narrowed by whichever filters above are set.
  List<TransferRecord> get transfersFiltered {
    if (!transferFiltersActive) return transfers;
    return transfers.where((t) {
      if (transferFilterFrom != null) {
        final from = DateTime(
          transferFilterFrom!.year,
          transferFilterFrom!.month,
          transferFilterFrom!.day,
        );
        final created = DateTime(
          t.createdAt.year,
          t.createdAt.month,
          t.createdAt.day,
        );
        if (created.isBefore(from)) return false;
      }
      if (transferFilterTo != null) {
        final to = DateTime(
          transferFilterTo!.year,
          transferFilterTo!.month,
          transferFilterTo!.day,
        );
        final created = DateTime(
          t.createdAt.year,
          t.createdAt.month,
          t.createdAt.day,
        );
        if (created.isAfter(to)) return false;
      }
      if (transferFilterOrgIds.isNotEmpty &&
          !transferFilterOrgIds.contains(t.toOrgId)) {
        return false;
      }
      if (transferFilterSerialStart.isNotEmpty &&
          t.serialEnd.compareTo(transferFilterSerialStart) < 0) {
        return false;
      }
      if (transferFilterSerialEnd.isNotEmpty &&
          t.serialStart.compareTo(transferFilterSerialEnd) > 0) {
        return false;
      }
      return true;
    }).toList();
  }

  // ---- transfer invoice attach (shared by admin + distributor) --------------
  // Unlike the sales flow's attachPhoto/attachPdf, this is a real pick or
  // capture, cropped and compressed to ~1024 KB (util/image_compress.dart).
  // The upload itself is deliberately *not* done here — it only happens once
  // the transfer is actually submitted (see createTransfer()/
  // createDealerTransfer()), so picking a photo and then abandoning the form
  // never leaves an orphaned file in the `transfer-invoices` bucket. Shared
  // between the two new-transfer flows below since the mechanics are
  // identical regardless of which one calls it (mirrors how `_serialPreview`
  // already backs both `tSerials`/`dtSerials`).
  final ImagePicker _imagePicker = ImagePicker();

  // Forest green, matched by hex rather than importing AppColors — AppState
  // otherwise has no dependency on the theme layer, and this is just a
  // native crop screen's toolbar tint, not a real UI concern of this class.
  static const _forest = Color(0xFF163726);

  // Brand gold, for the same reason. It marks the active crop control, which
  // sits on both a white strip and a near-black one, so forest vanished.
  static const _gold = Color(0xFF8F6415);

  Future<({Uint8List bytes, String filename})?> _pickAndCompress(
    ImageSource source, {
    String title = 'Crop invoice',
    bool square = false,
  }) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 92,
      requestFullMetadata: false,
    );
    if (picked == null) return null;

    // A previous pick can still be held by the image cache under a reused
    // path; drop it so the preview always shows the photo just picked.
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();

    // The crop screen is native-only. On the web the picked photo is used as
    // it is.
    if (kIsWeb) {
      final original = await picked.readAsBytes();
      final compressed = await compressToTargetSize(original);
      return (bytes: compressed, filename: _uniqueName(picked.name));
    }

    // Cancelling the crop abandons the whole attach, same as cancelling the
    // picker — there's no picked-but-uncropped state to fall back to.
    final cropped = await ImageCropper().cropImage(
      sourcePath: picked.path,
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 95,
      aspectRatio: square ? const CropAspectRatio(ratioX: 1, ratioY: 1) : null,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: title,
          toolbarColor: _forest,
          toolbarWidgetColor: const Color(0xFFFFFFFF),
          activeControlsWidgetColor: _gold,
          // Light status and gesture bar icons, over the dark toolbars.
          statusBarLight: false,
          navBarLight: false,
          lockAspectRatio: square,
        ),
        IOSUiSettings(title: title),
      ],
    );
    if (cropped == null) return null;

    final original = await cropped.readAsBytes();
    final compressed = await compressToTargetSize(original);
    return (bytes: compressed, filename: _uniqueName(picked.name));
  }

  /// What to tell the user when a photo could not be picked. iOS never asks
  /// again after a refusal, so only its Settings can turn access back on;
  /// Android usually asks again, so the wording covers both.
  static String _photoError(
    Object error, {
    String fallback = 'Could not attach that photo. Please try again.',
  }) {
    final code = error is PlatformException ? error.code : '';
    if (code.startsWith('camera_access_')) {
      return 'This app can’t use the camera. Allow it when asked, or turn it '
          'on in your phone’s Settings.';
    }
    if (code.startsWith('photo_access_')) {
      return 'This app can’t open your photos. Allow it when asked, or turn '
          'it on in your phone’s Settings.';
    }
    return fallback;
  }

  /// Every attach gets its own name, so nothing downstream (upload path, a
  /// cached preview) can confuse it with an earlier photo.
  static String _uniqueName(String picked) {
    final base = picked.isEmpty ? 'photo.jpg' : picked;
    return '${DateTime.now().microsecondsSinceEpoch}_$base';
  }

  /// Session-only cache so the invoice card on a transfer's detail screen
  /// doesn't re-fetch every rebuild. Screens never call [repository]
  /// directly anywhere in this app — this keeps that boundary for viewing
  /// too, not just attaching.
  final Map<String, Uint8List> _invoiceImageCache = {};

  Future<Uint8List?> loadInvoiceImage(String path) async {
    final cached = _invoiceImageCache[path];
    if (cached != null) return cached;
    try {
      // Photos from the newer flows (returns, sale invoices) live in the
      // shared uploads bucket under the uploader's org folder.
      final bytes = path.startsWith('upload:')
          ? await repository.downloadFile(path.substring(7))
          : await repository.downloadTransferInvoice(path);
      _invoiceImageCache[path] = bytes;
      return bytes;
    } on RepositoryException {
      return null;
    }
  }

  // ---- admin: new transfer -------------------------------------------------
  // Starts empty and stays empty until someone is picked: a recipient filled
  // in for the user is one tap away from sending stock to the wrong place.
  String tTo = '', tErr = '';

  /// Serial ranges on the admin sale form; always at least one.
  List<RangeDraft> tRanges = [RangeDraft()];

  String get tStart => tRanges.first.start;
  String get tEnd => tRanges.first.end;
  String tInvoiceErr = '';
  bool tAttachingInvoice = false;

  /// Held locally — cropped and compressed, ready to upload — until the
  /// transfer is actually submitted. Nothing touches the `transfer-invoices`
  /// bucket before then.
  Uint8List? tInvoiceBytes;
  String tInvoiceFilename = '';

  String get tInvoiceMeta =>
      tInvoiceBytes == null ? '' : _invoiceMetaLabel(tInvoiceBytes!);

  Future<void> _attachTransferInvoice(ImageSource source) async {
    tInvoiceErr = '';
    tAttachingInvoice = true;
    _notify();
    try {
      final result = await _pickAndCompress(source);
      tAttachingInvoice = false;
      if (result != null) {
        tInvoiceBytes = result.bytes;
        tInvoiceFilename = result.filename;
      }
      _notify();
    } catch (e) {
      // Picker/cropper/compression failures — without this the spinner
      // above would stay stuck forever on anything other than success
      // (e.g. the crop screen failing to launch).
      tAttachingInvoice = false;
      tInvoiceErr = _photoError(e);
      _notify();
    }
  }

  Future<void> attachTransferPhoto() =>
      _attachTransferInvoice(ImageSource.camera);
  Future<void> attachTransferFromGallery() =>
      _attachTransferInvoice(ImageSource.gallery);

  void clearTransferInvoice() {
    tInvoiceBytes = null;
    tInvoiceFilename = '';
    tInvoiceErr = '';
    notifyListeners();
  }

  /// Shortcuts for the first range, kept for single-range callers.
  void setTStart(String v) =>
      setRangeStart(SaleForm.admin, tRanges.first.id, v);
  void setTEnd(String v) => setRangeEnd(SaleForm.admin, tRanges.first.id, v);

  void setTTo(String id) {
    if (id != tTo) _dropReplacementRanges(SaleForm.admin);
    tTo = id;
    tErr = '';
    notifyListeners();
  }

  /// Opens the sale form addressed to [orgId], from that distributor's page.
  void startTransferTo(String orgId) {
    _addressForm(SaleForm.admin, orgId);
    go('aTransferNew');
  }

  /// Opens the sale form with nobody picked, unless an unfinished one is
  /// waiting to be carried on with.
  void startNewTransfer() {
    final admin = orgRole == OrgRole.admin;
    _addressForm(admin ? SaleForm.admin : SaleForm.distributor, '');
    go(admin ? 'aTransferNew' : 'dTransferNew');
  }

  /// Points [form] at [orgId], or at nobody when it is empty.
  ///
  /// Serials and an invoice entered for one org never follow the form to
  /// another, and a recipient left from a form nothing was entered on does
  /// not come back filled in.
  void _addressForm(SaleForm form, String orgId) {
    final admin = form == SaleForm.admin;
    final current = admin ? tTo : dtTo;
    final untouched =
        rangesFor(form).every((r) => r.isBlank) &&
        (admin ? tInvoiceBytes : dtInvoiceBytes) == null;
    final reset = orgId.isEmpty
        ? untouched
        : current.isNotEmpty && current != orgId;
    if (reset) _setRanges(form, [RangeDraft()]);
    if (admin) {
      if (reset) {
        tInvoiceBytes = null;
        tInvoiceFilename = '';
      }
      if (reset || orgId.isNotEmpty) tTo = orgId;
      tErr = tInvoiceErr = '';
    } else {
      if (reset) {
        dtInvoiceBytes = null;
        dtInvoiceFilename = '';
      }
      if (reset || orgId.isNotEmpty) dtTo = orgId;
      dtErr = dtInvoiceErr = '';
    }
  }

  /// Opens the sale form addressed to the first org still owed replacements,
  /// so its owed panel is showing — from the "send replacements" shortcuts.
  void sendOwedReplacements() {
    final owed =
        faultyOwed
            .where((o) => o.owed > 0 && replacementsAvailable(o.modelCode) > 0)
            .firstOrNull ??
        faultyOwed.where((o) => o.owed > 0).firstOrNull;
    if (owed == null) {
      startNewTransfer();
    } else if (orgRole == OrgRole.admin) {
      startTransferTo(owed.orgId);
    } else {
      _addressForm(SaleForm.distributor, owed.orgId);
      go('dTransferNew');
    }
  }

  // ---- shared: serial ranges on a sale to a distributor/dealer --------------

  /// Faulty units returned to this org, and what is still owed back.
  List<FaultyOwed> faultyOwed = const [];

  /// A dealer's own swaps: faulty units sent to the distributor and what is
  /// still to be replaced. Loaded for dealers only.
  List<FaultyPending> faultyPending = const [];

  /// Units a dealer is short after warranty swaps.
  int get pendingReplacementTotal =>
      faultyPending.fold<int>(0, (sum, p) => sum + p.pending);

  Future<List<FaultyPending>> _loadFaultyPending(
    String org,
    OrgRole role,
  ) async {
    if (role != OrgRole.dealer) return const [];
    try {
      return await repository.faultyPending(org);
    } on RepositoryException {
      // The dashboard still has to render if this one figure cannot load.
      return const [];
    }
  }

  /// Replacement units Admin has sent this distributor, per product type.
  /// Empty for Admin, who makes replacements rather than passing them on.
  List<ReplacementsReady> replacementsReady = const [];

  /// The units behind [replacementsReady] still in this distributor's stock,
  /// which are the only ones it can pick. Null until they have loaded.
  List<ReplacementUnit>? replacementUnits;

  Future<List<ReplacementUnit>?> _loadReplacementUnits(
    String org,
    OrgRole role,
  ) async {
    if (role != OrgRole.distributor) return null;
    try {
      return await repository.replacementUnits(org);
    } on RepositoryException {
      // Keeps the last copy; nothing else on screen depends on it.
      return replacementUnits;
    }
  }

  /// Units a distributor can pick to replace [owed]'s faulty ones.
  List<ReplacementUnit> replacementChoices(FaultyOwed owed) => [
    for (final u in replacementUnits ?? const <ReplacementUnit>[])
      if (u.replacesModel == (owed.modelCode ?? '')) u,
  ];

  /// How many of the units Admin sent for [replacesModel] have to be kept for
  /// dealers still owed one. Sent as ordinary stock, a unit would leave its
  /// dealer owed with nothing left to pick.
  int _replacementsReserved(String replacesModel) {
    final owed = faultyOwed
        .where((o) => (o.modelCode ?? '') == replacesModel)
        .fold(0, (sum, o) => sum + o.owed);
    final ready = replacementsAvailable(replacesModel);
    return ready < owed ? ready : owed;
  }

  /// Serials of the replacement units that ordinary ranges on the form would
  /// use up although dealers are owed them.
  List<String> _reservedInRanges(SaleForm form) {
    if (!waitsForAdminReplacements) return const [];
    final units = replacementUnits ?? const <ReplacementUnit>[];
    final rows = saleRangesFor(form).where((r) => r.count > 0).toList();
    final out = <String>[];
    for (final type in {for (final u in units) u.replacesModel}) {
      final ofType = units.where((u) => u.replacesModel == type).toList();
      final used = [
        for (final u in ofType)
          if (rows.any(
            (r) =>
                r.start.compareTo(u.serial) <= 0 &&
                r.end.compareTo(u.serial) >= 0,
          ))
            u.serial,
      ];
      if (used.isNotEmpty &&
          ofType.length - used.length < _replacementsReserved(type)) {
        out.addAll(used);
      }
    }
    return out;
  }

  /// Held blocks that can go out as ordinary stock, leaving out those kept
  /// back as replacements.
  List<StockRange> get sellableStockRanges {
    if (!waitsForAdminReplacements) return stockRanges;
    final units = replacementUnits ?? const <ReplacementUnit>[];
    return stockRanges.where((held) {
      final unit = units.where((u) => u.serial == held.start).firstOrNull;
      if (unit == null) return true;
      final total = units
          .where((u) => u.replacesModel == unit.replacesModel)
          .length;
      return total - held.count >= _replacementsReserved(unit.replacesModel);
    }).toList();
  }

  /// True for a block of stock Admin sent as replacements for faulty units. A
  /// block never mixes transfers, so its first serial speaks for all of it.
  bool isReplacementStock(StockRange held) =>
      replacementUnits?.any((u) => u.serial == held.start) ?? false;

  /// False for a replacement a distributor has on the form that is not, or no
  /// longer, one of the units Admin sent it.
  bool _isPickable(RangeDraft r) {
    final units = replacementUnits;
    if (!waitsForAdminReplacements || units == null) return true;
    return units.any(
      (u) => u.serial == r.start && u.replacesModel == (r.replacesModel ?? ''),
    );
  }

  /// True when this org has to wait for Admin's replacements before sending
  /// its own: a distributor passes on what Admin sent it.
  bool get waitsForAdminReplacements => orgRole == OrgRole.distributor;

  /// Replacement units of [modelCode] this org can still send: unlimited for
  /// Admin, what Admin has sent and not yet passed on for a distributor.
  int replacementsAvailable(String? modelCode) {
    if (!waitsForAdminReplacements) return 1 << 30;
    return replacementsReady
            .where((r) => (r.modelCode ?? '') == (modelCode ?? ''))
            .firstOrNull
            ?.available ??
        0;
  }

  /// Owed rows this org can act on now: for a distributor, only the types
  /// Admin has already sent replacements for.
  bool get canSendReplacementsNow => faultyOwed.any(
    (o) => o.owed > 0 && replacementsAvailable(o.modelCode) > 0,
  );

  /// Replacements this org still owes [orgId], one row per product type.
  List<FaultyOwed> owedTo(String orgId) =>
      faultyOwed.where((o) => o.orgId == orgId && o.owed > 0).toList();

  List<RangeDraft> rangesFor(SaleForm form) =>
      form == SaleForm.admin ? tRanges : dtRanges;

  /// The rows of the "Serial ranges" list. Replacements are entered in the
  /// faulty-units panel instead; see [replacementSerials].
  List<RangeDraft> saleRangesFor(SaleForm form) =>
      rangesFor(form).where((r) => !r.replacement).toList();

  /// Replacement serials entered on the form for [owed]'s product type, one
  /// row each. Some may still be half typed.
  List<RangeDraft> replacementSerials(SaleForm form, FaultyOwed owed) =>
      rangesFor(form)
          .where(
            (r) =>
                r.replacement &&
                (r.replacesModel ?? '') == (owed.modelCode ?? '') &&
                _isPickable(r),
          )
          .toList();

  /// What the form shows, and so what it sends. Left out are replacements the
  /// panel has no place for: their faulty units are no longer owed, or a
  /// distributor no longer has the unit to pick.
  List<RangeDraft> _shownRanges(SaleForm form) {
    final owed = {
      for (final o in owedTo(_recipientOf(form))) o.modelCode ?? '',
    };
    return rangesFor(form)
        .where(
          (r) =>
              !r.replacement ||
              (owed.contains(r.replacesModel ?? '') && _isPickable(r)),
        )
        .toList();
  }

  void _setRanges(SaleForm form, List<RangeDraft> ranges) {
    if (form == SaleForm.admin) {
      tRanges = _arranged(ranges);
    } else {
      dtRanges = _arranged(ranges);
    }
  }

  /// Ordinary rows first, always at least one, then the replacements, which
  /// are single serials. Drafts saved when they were ranges lose those ranges.
  static List<RangeDraft> _arranged(List<RangeDraft> ranges) {
    final ordinary = ranges.where((r) => !r.replacement).toList();
    return [
      if (ordinary.isEmpty) RangeDraft() else ...ordinary,
      ...ranges.where((r) => r.replacement && !r.isBlank && r.start == r.end),
    ];
  }

  String _recipientOf(SaleForm form) => form == SaleForm.admin ? tTo : dtTo;

  void _clearRangeError(SaleForm form) {
    if (form == SaleForm.admin) {
      tErr = '';
    } else {
      dtErr = '';
    }
  }

  RangeDraft? _range(SaleForm form, int id) =>
      rangesFor(form).where((r) => r.id == id).firstOrNull;

  void setRangeStart(SaleForm form, int id, String v) {
    _range(form, id)?.start = v.trim();
    notifyListeners();
  }

  void setRangeEnd(SaleForm form, int id, String v) {
    _range(form, id)?.end = v.trim();
    notifyListeners();
  }

  void setRangeModel(SaleForm form, int id, String? code) {
    final range = _range(form, id);
    // Replacements take their type from the faulty units.
    if (range == null || range.replacement) return;
    range.modelCode = code;
    _clearRangeError(form);
    notifyListeners();
  }

  void addRange(SaleForm form) {
    final ranges = rangesFor(form);
    // Start the new row on the type used last — most sales are one type.
    final lastType = ranges.where((r) => !r.replacement).lastOrNull?.modelCode;
    _setRanges(form, [...ranges, RangeDraft(modelCode: lastType)]);
    notifyListeners();
  }

  /// The ordinary row on the form that sends exactly the block [held], if any.
  RangeDraft? rangeForStock(SaleForm form, StockRange held) => rangesFor(form)
      .where(
        (r) => !r.replacement && r.start == held.start && r.end == held.end,
      )
      .firstOrNull;

  /// Puts a whole block of held stock on the form, or takes it off again.
  /// Fills the first empty row before adding another.
  void toggleStockRange(SaleForm form, StockRange held) {
    final existing = rangeForStock(form, held);
    if (existing != null) {
      removeRange(form, existing.id);
      return;
    }
    final ranges = rangesFor(form);
    final blank = ranges.indexWhere((r) => r.isBlank && !r.replacement);
    // One product type in stock can only be that one. Otherwise the user picks:
    // the block's own type is not known here, and the last row's may differ.
    final onlyType = stockByModel.length == 1
        ? productTypeByCode(stockByModel.first.code)?.code
        : null;
    // A new row rather than an edited one: its fields read their text once.
    final fresh = RangeDraft(
      start: held.start,
      end: held.end,
      modelCode: (blank < 0 ? null : ranges[blank].modelCode) ?? onlyType,
    );
    _setRanges(
      form,
      blank < 0 ? [...ranges, fresh] : ([...ranges]..[blank] = fresh),
    );
    _clearRangeError(form);
    notifyListeners();
  }

  /// Takes what is in [owed]'s serial boxes, skipping the empty ones. [model]
  /// only counts for faulty units returned without a product type; any other
  /// type is fixed.
  void setReplacementSerials(
    SaleForm form,
    FaultyOwed owed,
    Iterable<String> serials, {
    String? model,
  }) {
    final code = owed.modelCode ?? '';
    _setRanges(form, [
      ...rangesFor(
        form,
      ).where((r) => !r.replacement || (r.replacesModel ?? '') != code),
      for (final s in serials.map((s) => s.trim()))
        if (s.isNotEmpty)
          RangeDraft(
            start: s,
            end: s,
            modelCode: code.isEmpty ? model : code,
            replacement: true,
            replacesModel: code,
          ),
    ]);
    _clearRangeError(form);
    notifyListeners();
  }

  /// Picks [unit] to replace one of [owed]'s faulty units, or puts it back.
  /// When only one can go, picking another swaps it.
  void toggleReplacementUnit(
    SaleForm form,
    FaultyOwed owed,
    ReplacementUnit unit,
  ) {
    final limit = replacementLimit(owed);
    final picked = {for (final r in replacementSerials(form, owed)) r.start};
    if (!picked.remove(unit.serial)) {
      if (limit == 1) picked.clear();
      if (picked.length >= limit) return;
      picked.add(unit.serial);
    }
    // Units for untyped faulty ones carry their own type; picking differently
    // typed ones together is fine, so each row takes its unit's.
    final units = replacementChoices(owed);
    setReplacementSerials(form, owed, picked);
    for (final r in replacementSerials(form, owed)) {
      r.modelCode ??= units
          .where((u) => u.serial == r.start)
          .firstOrNull
          ?.modelCode;
    }
    notifyListeners();
  }

  /// Why the complete replacement [serial] cannot be sent, or null when it
  /// can or is still being typed.
  String? replacementConflict(SaleForm form, String serial) {
    if (serial.length < 8) return null;
    if (!isValidSerial(serial)) return '$serial is not an 8-digit serial.';
    final rows = rangesFor(form);
    if (rows.where((r) => r.replacement && r.start == serial).length > 1) {
      return '$serial is entered more than once.';
    }
    final inRange = rows.any(
      (r) =>
          !r.replacement &&
          r.count > 0 &&
          r.start.compareTo(serial) <= 0 &&
          r.end.compareTo(serial) >= 0,
    );
    return inRange
        ? '$serial is already in a serial range on this sale.'
        : null;
  }

  /// Most replacements that can go out now for [owed].
  int replacementLimit(FaultyOwed owed) {
    final ready = replacementsAvailable(owed.modelCode);
    return ready < owed.owed ? ready : owed.owed;
  }

  void removeRange(SaleForm form, int id) {
    _setRanges(form, rangesFor(form).where((r) => r.id != id).toList());
    _clearRangeError(form);
    notifyListeners();
  }

  /// Replacement rows belong to one recipient's faulty units; picking someone
  /// else makes them meaningless.
  void _dropReplacementRanges(SaleForm form) =>
      _setRanges(form, saleRangesFor(form));

  /// Replacement units already on the form for [owed]'s product type.
  int replacementOnForm(SaleForm form, FaultyOwed owed) =>
      replacementSerials(form, owed).fold(0, (sum, r) => sum + r.count);

  /// Total units across every complete range on the form.
  int rangesTotal(SaleForm form) =>
      _shownRanges(form).fold(0, (sum, r) => sum + r.count);

  /// How many of [rangesTotal] are replacements for faulty units.
  int replacementsTotal(SaleForm form) => _shownRanges(
    form,
  ).where((r) => r.replacement).fold(0, (sum, r) => sum + r.count);

  /// Checks the form's ranges and returns the ones to send, or an error.
  ({List<TransferRangeInput> ranges, String? error}) _validatedRanges(
    SaleForm form,
  ) {
    // Someone else may have sent these replacements while this form was open.
    // Say so, rather than sending the sale without them.
    final shown = _shownRanges(form);
    final settled = rangesFor(
      form,
    ).where((r) => !r.isBlank && !shown.contains(r)).toList();
    if (settled.isNotEmpty) {
      _setRanges(form, shown);
      return (
        ranges: const [],
        error:
            '${settled.map((r) => r.start).join(', ')} can no longer be sent '
            'as ${settled.length == 1 ? 'a replacement' : 'replacements'}, so '
            '${settled.length == 1 ? 'it was' : 'they were'} taken off this '
            'sale. Check the sale and send again.',
      );
    }
    if (waitsForAdminReplacements &&
        replacementUnits == null &&
        // Unknown, so nothing can tell which stock has to be kept back.
        faultyOwed.any((o) => o.owed > 0)) {
      unawaited(_reloadFaultyOwed());
      return (
        ranges: const [],
        error:
            'The replacement units Admin sent have not loaded yet. Try again '
            'in a moment.',
      );
    }
    final reserved = _reservedInRanges(form);
    if (reserved.isNotEmpty) {
      final some = reserved.take(5).join(', ');
      return (
        ranges: const [],
        error:
            '$some${reserved.length > 5 ? ' and ${reserved.length - 5} more' : ''} '
            'came from Admin to replace faulty units. Leave '
            '${reserved.length == 1 ? 'it' : 'them'} out of the serial ranges '
            'and send from "Faulty units to replace".',
      );
    }
    final drafts = shown.where((r) => !r.isBlank).toList();
    final rows = saleRangesFor(form);
    if (drafts.isEmpty) {
      return (ranges: const [], error: 'Add at least one serial range.');
    }
    final out = <TransferRangeInput>[];
    for (final d in drafts) {
      final type = productTypeByCode(d.modelCode)?.label;
      final label = d.replacement
          ? 'The replacement serial${type == null ? '' : ' for $type'}'
          : rows.length == 1
          ? 'The range'
          : 'Range ${rows.indexOf(d) + 1}';
      if (d.replacement) {
        final problem = d.start.length < 8
            ? '$label (${d.start}) is not complete. Enter all 8 digits, or '
                  'clear the box.'
            : replacementConflict(form, d.start);
        if (problem != null) return (ranges: const [], error: problem);
      }
      if (!isValidSerial(d.start) || !isValidSerial(d.end)) {
        return (
          ranges: const [],
          error: 'Serials are 8 digits, e.g. 06260001.',
        );
      }
      if (int.parse(d.end) < int.parse(d.start)) {
        return (
          ranges: const [],
          error: '$label ends lower than it starts. Swap them around.',
        );
      }
      if (d.modelCode == null || productTypeByCode(d.modelCode) == null) {
        return (
          ranges: const [],
          error: 'Pick a product type for ${label.toLowerCase()}.',
        );
      }
      out.add(
        TransferRangeInput(
          start: d.start,
          end: d.end,
          modelCode: d.modelCode!,
          replacement: d.replacement,
          replacesModel: d.replacesModel,
        ),
      );
    }
    // Two ranges covering the same serial would send it twice.
    final sorted = [...out]..sort((a, b) => a.start.compareTo(b.start));
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i].start.compareTo(sorted[i - 1].end) <= 0) {
        return (
          ranges: const [],
          error:
              '${_spanLabel(sorted[i - 1])} and ${_spanLabel(sorted[i])} '
              'overlap.',
        );
      }
    }
    for (final owed in owedTo(_recipientOf(form))) {
      final onForm = replacementOnForm(form, owed);
      if (onForm > owed.owed) {
        return (
          ranges: const [],
          error:
              '${owed.typeLabel}: $onForm replacement units added, but only '
              '${owed.owed} faulty ${owed.owed == 1 ? 'unit is' : 'units are'} owed.',
        );
      }
      final ready = replacementsAvailable(owed.modelCode);
      if (onForm > ready) {
        return (
          ranges: const [],
          error: ready == 0
              ? '${owed.typeLabel}: Admin has not sent you replacement units '
                    'of this type yet.'
              : '${owed.typeLabel}: $onForm replacement units added, but only '
                    '$ready ${ready == 1 ? 'has' : 'have'} arrived from Admin.',
        );
      }
    }
    // Each replacement goes out as its own single serial, never as a range.
    return (ranges: sorted, error: null);
  }

  static String _spanLabel(TransferRangeInput r) =>
      r.start == r.end ? r.start : '${r.start}–${r.end}';

  Future<void> _reloadFaultyOwed() async {
    final session = _sessionSeq;
    final org = orgId;
    final role = orgRole;
    try {
      final owed = await repository.faultyOwed(org);
      final ready = role == OrgRole.distributor
          ? await repository.replacementsReady(org)
          : const <ReplacementsReady>[];
      final units = await _loadReplacementUnits(org, role);
      // Signed out meanwhile: these belong to the previous user.
      if (_disposed || session != _sessionSeq) return;
      faultyOwed = owed;
      replacementsReady = ready;
      replacementUnits = units;
      _notify();
    } on RepositoryException {
      // Keeps the last copy; the server re-checks replacement counts anyway.
    }
  }

  OrgSummary? get tToOrg => distributors.where((o) => o.id == tTo).firstOrNull;

  /// Serials generated for the live range preview, capped so a huge or
  /// mistyped range (eg. a missing digit) can't hang the UI rendering
  /// thousands of chips; [_serialPreviewRemaining] reports what got cut.
  static const int _serialPreviewCap = 300;

  ({List<String> serials, int remaining}) _serialPreview(
    String start,
    String end,
  ) {
    if (start.length != 8 || end.length != 8) {
      return (serials: const [], remaining: 0);
    }
    final s = int.tryParse(start), e = int.tryParse(end);
    if (s == null || e == null || e < s) {
      return (serials: const [], remaining: 0);
    }
    final count = e - s + 1;
    final take = count > _serialPreviewCap ? _serialPreviewCap : count;
    return (
      serials: List.generate(take, (i) => (s + i).toString().padLeft(8, '0')),
      remaining: count - take,
    );
  }

  List<String> get tSerials => _serialPreview(tStart, tEnd).serials;
  int get tSerialsRemaining => _serialPreview(tStart, tEnd).remaining;

  String get tCount {
    if (tStart.length == 8 && tEnd.length == 8) {
      final s = int.tryParse(tStart), e = int.tryParse(tEnd);
      if (s != null && e != null && e >= s) return (e - s + 1).toString();
    }
    return '—';
  }

  bool creatingTransfer = false;

  /// The ranges sent by the last admin sale, for the confirmation screen.
  List<TransferRecord> lastBatch = const [];

  /// Why the server refused Admin's serials. Admin may send any new serial, so
  /// it is never about holding stock: the units have already gone out. Names
  /// the replacement serials that have, since each of those must be free.
  Future<String> _adminSerialsError(List<TransferRangeInput> ranges) async {
    const most = 20;
    final serials = [
      for (final r in ranges)
        if (r.replacement)
          for (var i = 0; i < r.count; i++)
            (int.parse(r.start) + i).toString().padLeft(8, '0'),
    ].take(most);
    try {
      final traces = await Future.wait(serials.map(repository.traceSerial));
      final gone = [
        for (final t in traces)
          if (t.pump case final pump?
              when pump.ownerOrgId != orgId ||
                  pump.status != PumpStatus.inStock)
            t.serial,
      ];
      if (gone.isNotEmpty) {
        return gone.length == 1
            ? 'Replacement serial ${gone.first} has already been sent or used. '
                  'Enter a different one.'
            : 'Replacement serials ${gone.join(', ')} have already been sent '
                  'or used. Enter different ones.';
      }
    } catch (_) {
      // The lookup only makes the message more exact.
    }
    return 'Some serials on this sale have already been sent or sold. Use '
        'serials that have not gone out yet.';
  }

  Future<void> createTransfer() async {
    if (tTo.isEmpty || tToOrg == null) {
      tErr = 'Pick a distributor to send to.';
      _notify();
      return;
    }
    final checked = _validatedRanges(SaleForm.admin);
    if (checked.error != null) {
      tErr = checked.error!;
      _notify();
      return;
    }

    // Fixed now: the picker still works while the invoice uploads, and the
    // checked ranges must not follow it to someone else.
    final toOrg = tTo;
    tErr = '';
    creatingTransfer = true;
    _notify();

    try {
      // The invoice, if any, only reaches the `transfer-invoices` bucket
      // here — attaching one earlier just held the compressed bytes locally,
      // so abandoning the form never leaves an orphaned upload.
      final invoiceBytes = tInvoiceBytes;
      final invoicePath = invoiceBytes == null
          ? null
          : await repository.uploadTransferInvoice(
              fromOrgId: orgId,
              toOrgId: toOrg,
              bytes: invoiceBytes,
              filename: tInvoiceFilename,
            );
      final invoiceMeta = invoiceBytes == null
          ? null
          : _invoiceMetaLabel(invoiceBytes);

      // Every range goes in one call, so either all of them land or none.
      final created = await repository.createTransferBatch(
        fromOrgId: orgId,
        toOrgId: toOrg,
        ranges: checked.ranges,
        invoicePath: invoicePath,
        invoiceMeta: invoiceMeta,
      );
      if (_disposed) return;
      creatingTransfer = false;
      // Every field on the form starts over for the next sale.
      tTo = '';
      tRanges = [RangeDraft()];
      tInvoiceBytes = null;
      tInvoiceFilename = '';
      tInvoiceErr = '';
      // Ownership already moved, so admin's own stock and the distributor's
      // count in the directory are both stale until this lands. The sale is
      // saved either way: a failed reload must not read as a failed sale.
      try {
        final refreshed = await Future.wait([
          repository.stockFor(orgId),
          repository.directory(OrgRole.distributor),
          repository.transfersFrom(orgId),
          repository.faultyOwed(orgId),
        ]);
        stock = refreshed[0] as StockSnapshot;
        distributors = refreshed[1] as List<OrgSummary>;
        transfers = refreshed[2] as List<TransferRecord>;
        faultyOwed = refreshed[3] as List<FaultyOwed>;
      } on RepositoryException {
        // The live reload or the next screen visit catches up.
      }
      if (_disposed) return;
      // The RPC rows carry no joined org names — swap in the refreshed list's
      // copies, which do, so the done screen has something to show.
      final ids = created.map((t) => t.id).toSet();
      final withNames = transfers.where((t) => ids.contains(t.id)).toList();
      lastBatch = withNames.length == created.length ? withNames : created;
      lastBatch = [...lastBatch]
        ..sort((a, b) => a.serialStart.compareTo(b.serialStart));
      selectedTransfer = lastBatch.first;
      go('aTransferDone');
    } on RepositoryException catch (e) {
      final message = e.kind == RepoFailureKind.serialsUnavailable
          ? await _adminSerialsError(checked.ranges)
          : e.message;
      if (_disposed) return;
      creatingTransfer = false;
      tErr = message;
      _notify();
    }
  }

  // ---- admin: returns -------------------------------------------------------
  /// Return ids Admin has opened this session. Session-only — there's no
  /// server-side "seen" state, so a reload or a different admin sees every
  /// entry as unseen again. This isn't a decision like the old accept/reject
  /// status was; it's just "has anyone looked at this yet".
  final Set<String> _seenReturnIds = {};

  bool returnSeen(String id) => _seenReturnIds.contains(id);

  void openReturn(ReturnRecord record) {
    _seenReturnIds.add(record.id);
    selectedReturn = record;
    go('aReturnDetail');
  }

  /// The detail screens render whatever was last selected here, which is how a
  /// tapped list row decides what they show.
  void openTransfer(TransferRecord record) {
    selectedTransfer = record;
    go('aTransferDetail');
  }

  /// The distributor's own "Sales" tab: what it has sent on to dealers,
  /// narrowed by the search box. Farmer sales are not shown to distributors.
  List<TransferRecord> get dealerTransfersFiltered {
    final needle = q.trim().toLowerCase();
    if (needle.isEmpty) return transfers;
    return transfers
        .where(
          (t) =>
              t.id.toLowerCase().contains(needle) ||
              (t.toName ?? t.toOrgId).toLowerCase().contains(needle) ||
              t.rangeLabel.toLowerCase().contains(needle) ||
              (t.modelLabel ?? '').toLowerCase().contains(needle),
        )
        .toList();
  }

  void openDealerTransfer(TransferRecord record) {
    selectedTransfer = record;
    go('dTransferDetail');
  }

  /// Same idea as [openTransfer], for a row on the read-only "Incoming
  /// stock" list — reused by both the distributor and dealer screens, which
  /// share `IncomingTransfersScreen`/`IncomingTransferDetailScreen`.
  void openIncomingTransfer(TransferRecord record) {
    selectedTransfer = record;
    go(orgRole == OrgRole.distributor ? 'dIncomingDetail' : 'lIncomingDetail');
  }

  /// Serial ranges held by [selectedOrg], loaded on demand for its detail page.
  List<StockRange> selectedOrgRanges = const [];
  bool loadingOrgRanges = false;
  String orgRangesError = '';

  void openOrg(OrgSummary record) {
    selectedOrg = record;
    selectedOrgRanges = const [];
    go('aDistDetail');
    unawaited(_loadOrgRanges(record.id));
  }

  Future<void> _loadOrgRanges(String targetOrgId) async {
    // Tracked so the detail page can tell "still loading" and "failed" apart
    // from a distributor that really holds nothing.
    loadingOrgRanges = true;
    orgRangesError = '';
    try {
      final snapshot = await repository.stockFor(targetOrgId, serialSample: 0);
      if (_disposed || selectedOrg?.id != targetOrgId) return;
      selectedOrgRanges = snapshot.ranges;
    } on RepositoryException catch (e) {
      if (_disposed || selectedOrg?.id != targetOrgId) return;
      orgRangesError = e.message;
    }
    loadingOrgRanges = false;
    _notify();
  }

  void openSale(SaleRecord record) {
    selectedSale = record;
    go('lSaleDetail');
  }

  // ---- manage an organization (edit contact details / delete) ---------------
  // Presented as a sheet over whatever screen is showing rather than as another
  // entry in [screen], because it is an action on a row the user is already
  // looking at. It is deliberately not persisted by [toRestorationMap]: coming
  // back from a process death should restore the screen, not a half-typed modal.

  /// The org whose sheet is open, or null when none is.
  OrgSummary? manageOrg;

  /// What still references [manageOrg]; null until the count lands.
  OrgUsage? manageUsage;
  bool loadingUsage = false;

  String moName = '', moMobile = '', moPlace = '', moGst = '', moErr = '';
  String moEmail = '';
  bool savingOrgEdit = false;
  bool deletingOrg = false;
  bool resendingInvite = false;

  /// True once the counts are in and every one of them is zero.
  bool get canDeleteManagedOrg => manageUsage?.isEmpty ?? false;

  /// A write raised from the sheet is in flight. Everything in it goes inert
  /// while this is true, including the tap-the-scrim-to-close gesture — a save
  /// that is already on its way should not be dismissed out from under itself.
  bool get busyManagingOrg => savingOrgEdit || deletingOrg || resendingInvite;

  void openManage(OrgSummary record) {
    manageOrg = record;
    manageUsage = null;
    moErr = '';
    moName = record.org.name;
    moMobile = record.org.mobile ?? '';
    moEmail = record.org.email ?? '';
    moPlace = record.org.place ?? '';
    moGst = record.org.gst ?? '';
    loadingUsage = true;
    _notify();
    unawaited(_loadOrgUsage(record.id));
    _startPasswordWatch(record.id);
  }

  // The "has this org chosen a password yet" flag is read from the auth
  // schema, which the realtime channel does not cover — so while the sheet
  // offers "Resend password link", re-read the directory every few seconds.
  // The moment the org sets its password the resend controls disappear.
  Timer? _passwordWatch;

  void _startPasswordWatch(String orgId) {
    _passwordWatch?.cancel();
    final record = manageOrg;
    if (record == null || record.org.hasPassword) return;
    _passwordWatch = Timer.periodic(const Duration(seconds: 4), (t) async {
      final current = manageOrg;
      if (_disposed || current == null || current.id != orgId) {
        t.cancel();
        return;
      }
      if (resendingInvite || deletingOrg) return;
      try {
        final fresh = await repository.directory(current.org.role);
        if (_disposed || manageOrg?.id != orgId) return;
        final updated = fresh.where((o) => o.id == orgId).firstOrNull;
        if (updated == null || !updated.org.hasPassword) return;
        t.cancel();
        manageOrg = updated;
        if (current.org.role == OrgRole.distributor) {
          distributors = fresh;
        } else {
          dealers = fresh;
        }
        if (selectedOrg?.id == orgId) selectedOrg = updated;
        _notify();
      } on RepositoryException {
        // Try again on the next tick.
      }
    });
  }

  void closeManage() {
    _dismissSheets();
    _notify();
  }

  /// Clears any open sheet without notifying. Called by [go] and [back] as well
  /// as [closeManage], so a sheet can never outlive the screen it was opened
  /// over and reappear on top of an unrelated one.
  void _dismissSheets() {
    _passwordWatch?.cancel();
    _passwordWatch = null;
    manageOrg = null;
    manageUsage = null;
    loadingUsage = false;
    resendingInvite = false;
    moName = moMobile = moPlace = moGst = moErr = moEmail = '';
  }

  Future<void> _loadOrgUsage(String targetOrgId) async {
    try {
      final usage = await repository.organizationUsage(targetOrgId);
      if (_disposed || manageOrg?.id != targetOrgId) return;
      manageUsage = usage;
    } on RepositoryException catch (e) {
      if (_disposed || manageOrg?.id != targetOrgId) return;
      // Without the counts the delete stays disabled, which is the safe way to
      // fail: the edit half of the sheet still works.
      moErr = e.message;
    } finally {
      if (!_disposed && manageOrg?.id == targetOrgId) {
        loadingUsage = false;
        _notify();
      }
    }
  }

  void setMoName(String v) {
    moName = v;
    notifyListeners();
  }

  void setMoMobile(String v) {
    moMobile = v;
    notifyListeners();
  }

  void setMoPlace(String v) {
    moPlace = v;
    notifyListeners();
  }

  void setMoGst(String v) {
    moGst = v;
    notifyListeners();
  }

  void setMoEmail(String v) {
    moEmail = v;
    notifyListeners();
  }

  bool get moMobileError => moErr.isNotEmpty && !isValidMobile(moMobile);

  bool get moEmailError => moErr.isNotEmpty && !isValidEmail(moEmail);

  /// Re-issues the set-password link for the org in the sheet.
  ///
  /// The links are single-use and expire within the hour, so this is the
  /// ordinary remedy — the first one bounced, or expired before it was opened,
  /// or a mail scanner followed it. Deliberately reports success as "sent",
  /// not "delivered": the function knows only that the provider accepted it.
  Future<void> resendOrgInvite() async {
    final target = manageOrg;
    if (target == null || resendingInvite || savingOrgEdit || deletingOrg) {
      return;
    }

    moErr = '';
    resendingInvite = true;
    _notify();

    try {
      await repository.resendInvite(target.id);
      if (_disposed) return;
      resendingInvite = false;
      closeManage();
      flash('New password link sent to ${target.name}');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      resendingInvite = false;
      moErr = e.message;
      _notify();
    }
  }

  Future<void> saveOrgEdits() async {
    final target = manageOrg;
    if (target == null || savingOrgEdit) return;

    if (moName.trim().isEmpty) {
      moErr = 'Name is required.';
      _notify();
      return;
    }
    if (moPlace.trim().isEmpty) {
      moErr = 'Place is required.';
      _notify();
      return;
    }
    if (!isValidMobile(moMobile)) {
      moErr = 'Enter a valid 10-digit mobile number.';
      _notify();
      return;
    }
    final emailChanged =
        !target.org.hasPassword &&
        moEmail.trim().toLowerCase() !=
            (target.org.email ?? '').trim().toLowerCase();
    if (emailChanged && !isValidEmail(moEmail)) {
      moErr = 'Enter a valid email — the link to set a password goes there.';
      _notify();
      return;
    }
    moErr = '';
    savingOrgEdit = true;
    _notify();

    try {
      // The email first: it is the one change the server can refuse (taken,
      // or the user set a password meanwhile), and nothing else should land
      // half-saved if it does.
      OrgEmailUpdate? emailUpdate;
      if (emailChanged) {
        emailUpdate = await repository.updateOrganizationEmail(
          orgId: target.id,
          email: moEmail,
        );
        if (_disposed) return;
      }
      await repository.updateOrganization(
        orgId: target.id,
        name: moName,
        place: moPlace,
        mobile: moMobile,
        gst: moGst,
      );
      if (_disposed) return;
      savingOrgEdit = false;
      await _reloadAfterOrgChange(target);
      if (_disposed) return;
      closeManage();
      flash(
        emailUpdate == null
            ? '${target.name} updated'
            : emailUpdate.linkSent
            ? 'Email changed · new password link sent to ${emailUpdate.email}'
            : 'Email changed to ${emailUpdate.email}',
        duration: emailUpdate == null
            ? const Duration(milliseconds: 2600)
            : const Duration(seconds: 4),
      );
    } on RepositoryException catch (e) {
      if (_disposed) return;
      savingOrgEdit = false;
      moErr = e.message;
      _notify();
    }
  }

  Future<void> deleteManagedOrg() async {
    final target = manageOrg;
    if (target == null || deletingOrg) return;

    // The button is disabled without this, but the repository re-checks anyway
    // — the counts could be a few seconds stale by the time it is pressed.
    if (!canDeleteManagedOrg) {
      moErr = 'This record still has data against it.';
      _notify();
      return;
    }

    moErr = '';
    deletingOrg = true;
    _notify();

    try {
      await repository.deleteOrganization(target.id);
      if (_disposed) return;
      deletingOrg = false;

      // The detail screen behind the sheet is now showing a record that no
      // longer exists, so leave it before the sheet closes.
      final onItsDetailScreen =
          screen == 'aDistDetail' && selectedOrg?.id == target.id;
      if (onItsDetailScreen) selectedOrg = null;

      await _reloadAfterOrgChange(target);
      if (_disposed) return;
      closeManage();
      if (onItsDetailScreen) {
        go('aDist', asRoot: true);
      }
      flash('${target.name} deleted');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      deletingOrg = false;
      moErr = e.message;
      // The delete was refused because something references it after all;
      // re-read so the sheet can say what.
      unawaited(_loadOrgUsage(target.id));
      _notify();
    }
  }

  /// Pulls the directory the edited org belongs to, so the list row behind the
  /// sheet reflects the change without a manual refresh.
  Future<void> _reloadAfterOrgChange(OrgSummary target) async {
    try {
      final refreshed = await repository.directory(target.org.role);
      if (_disposed) return;
      if (target.org.role == OrgRole.distributor) {
        distributors = refreshed;
      } else {
        dealers = refreshed;
      }
      // The detail screen behind the sheet holds its own copy of the record
      // (`selectedOrg`) rather than reading it live off the list — without
      // this it would keep showing the pre-edit name and contact details
      // until the user left and re-opened it.
      if (selectedOrg?.id == target.id) {
        selectedOrg = refreshed.where((o) => o.id == target.id).firstOrNull;
      }
    } on RepositoryException {
      // The write succeeded; a stale list is a cosmetic problem that the next
      // navigation to the list fixes on its own.
    }
  }

  // ---- lookup / warranty check -------------------------------------------------
  String lookup = '';
  SerialTrace? trace;
  bool lookingUp = false;
  int _lookupSeq = 0;

  void setLookup(String v) {
    lookup = v;
    trace = null;
    // Drop any lookup still running for the old text, or its verdict would
    // land against the serial now in the field.
    _lookupSeq++;
    lookingUp = false;
    _notify();
  }

  Future<void> doLookup() async {
    final v = lookup.trim();
    if (v.isEmpty) return;

    final seq = ++_lookupSeq;
    lookingUp = true;
    _notify();

    try {
      final result = await repository.traceSerial(v);
      if (_disposed || seq != _lookupSeq) return;
      trace = result;
    } on RepositoryException catch (e) {
      if (_disposed || seq != _lookupSeq) return;
      trace = SerialTrace.notFound(v);
      flash(e.message);
    } finally {
      if (!_disposed && seq == _lookupSeq) {
        lookingUp = false;
        _notify();
      }
    }
  }

  /// Admin traces any serial that exists; a dealer's warranty check only counts
  /// a sale made by that dealer as "covered".
  bool get lookupFound => switch (orgRole) {
    OrgRole.dealer => (trace?.isSold ?? false) && trace!.soldBy(orgId),
    // A distributor's warranty check covers any sale its dealers made.
    OrgRole.distributor => trace?.isSold ?? false,
    OrgRole.admin => trace?.exists ?? false,
  };

  bool get lookupMissing => trace != null && !lookupFound;

  // ---- distributor: new dealer ----------------------------------------------
  String ddName = '', ddMobile = '', ddPlace = '', ddGst = '', ddErr = '';
  String ddEmail = '';

  void setDdName(String v) {
    ddName = v;
    notifyListeners();
  }

  void setDdMobile(String v) {
    ddMobile = v;
    notifyListeners();
  }

  void setDdEmail(String v) {
    ddEmail = v;
    notifyListeners();
  }

  bool get ddEmailError => ddErr.isNotEmpty && !isValidEmail(ddEmail);
  bool get ddMobileError => ddErr.isNotEmpty && !isValidMobile(ddMobile);

  void setDdPlace(String v) {
    ddPlace = v;
    notifyListeners();
  }

  void setDdGst(String v) {
    ddGst = v;
    notifyListeners();
  }

  /// Test-tools counterpart to [fillDemoDistributor] for the new-dealer form.
  void fillDemoDealer() {
    if (!kTestTools) return;
    final sample = randomDealerSample();
    ddName = sample.name;
    ddMobile = sample.mobile;
    ddEmail = sample.email;
    ddPlace = sample.place;
    ddGst = sample.gst;
    ddErr = '';
    _notify();
  }

  Future<void> saveDealer() async {
    if (savingOrg) return;
    if (ddName.isEmpty || ddPlace.isEmpty) {
      ddErr = 'Shop name and place are required.';
      _notify();
      return;
    }
    if (!isValidMobile(ddMobile)) {
      ddErr = 'Enter a valid 10-digit mobile number.';
      _notify();
      return;
    }
    if (!isValidEmail(ddEmail)) {
      ddErr = 'Enter a valid email — the link to set a password goes there.';
      _notify();
      return;
    }

    ddErr = '';
    savingOrg = true;
    _notify();
    final session = _sessionSeq;

    try {
      final created = await repository.createOrganization(
        type: OrgRole.dealer,
        name: ddName,
        place: ddPlace,
        mobile: ddMobile,
        email: ddEmail,
        gst: ddGst.isEmpty ? null : ddGst,
      );
      if (_disposed) return;
      // As in saveDist: the dealer exists, so a failed reload is not a
      // failed save.
      try {
        dealers = await repository.directory(OrgRole.dealer);
      } on RepositoryException {
        // The dealers screen reloads on its next visit.
      }
      if (_disposed || session != _sessionSeq) return;
      savingOrg = false;
      ddName = ddMobile = ddEmail = ddPlace = ddGst = '';
      _showOrgCreated(created, backScreen: 'dDealers');
    } on RepositoryException catch (e) {
      if (_disposed || session != _sessionSeq) return;
      savingOrg = false;
      ddErr = e.message;
      _notify();
    }
  }

  // ---- distributor: send stock to dealer -------------------------------------
  // Starts empty and stays empty until someone is picked: a recipient filled
  // in for the user is one tap away from sending stock to the wrong place.
  String dtTo = '', dtErr = '';

  /// Serial ranges on the distributor sale form; always at least one.
  List<RangeDraft> dtRanges = [RangeDraft()];

  String get dtStart => dtRanges.first.start;
  String get dtEnd => dtRanges.first.end;
  String dtInvoiceErr = '';
  bool dtAttachingInvoice = false;

  /// Same deferred-upload approach as [tInvoiceBytes] — nothing reaches the
  /// bucket until [createDealerTransfer] actually submits.
  Uint8List? dtInvoiceBytes;
  String dtInvoiceFilename = '';

  String get dtInvoiceMeta =>
      dtInvoiceBytes == null ? '' : _invoiceMetaLabel(dtInvoiceBytes!);

  Future<void> _attachDealerTransferInvoice(ImageSource source) async {
    dtInvoiceErr = '';
    dtAttachingInvoice = true;
    _notify();
    try {
      final result = await _pickAndCompress(source);
      dtAttachingInvoice = false;
      if (result != null) {
        dtInvoiceBytes = result.bytes;
        dtInvoiceFilename = result.filename;
      }
      _notify();
    } catch (e) {
      dtAttachingInvoice = false;
      dtInvoiceErr = _photoError(e);
      _notify();
    }
  }

  Future<void> attachDealerTransferPhoto() =>
      _attachDealerTransferInvoice(ImageSource.camera);
  Future<void> attachDealerTransferFromGallery() =>
      _attachDealerTransferInvoice(ImageSource.gallery);

  void clearDealerTransferInvoice() {
    dtInvoiceBytes = null;
    dtInvoiceFilename = '';
    dtInvoiceErr = '';
    notifyListeners();
  }

  void setDtStart(String v) =>
      setRangeStart(SaleForm.distributor, dtRanges.first.id, v);
  void setDtEnd(String v) =>
      setRangeEnd(SaleForm.distributor, dtRanges.first.id, v);

  void setDtTo(String id) {
    if (id != dtTo) _dropReplacementRanges(SaleForm.distributor);
    dtTo = id;
    dtErr = '';
    notifyListeners();
  }

  OrgSummary? get dtToOrg => dealers.where((o) => o.id == dtTo).firstOrNull;

  List<String> get dtSerials => _serialPreview(dtStart, dtEnd).serials;
  int get dtSerialsRemaining => _serialPreview(dtStart, dtEnd).remaining;

  String get dtCount {
    if (dtStart.length == 8 && dtEnd.length == 8) {
      final s = int.tryParse(dtStart), e = int.tryParse(dtEnd);
      if (s != null && e != null && e >= s) return (e - s + 1).toString();
    }
    return '—';
  }

  Future<void> createDealerTransfer() async {
    if (dtTo.isEmpty || dtToOrg == null) {
      dtErr = 'Pick a dealer to send to.';
      _notify();
      return;
    }
    final checked = _validatedRanges(SaleForm.distributor);
    if (checked.error != null) {
      dtErr = checked.error!;
      _notify();
      return;
    }

    // Fixed now: the picker still works while the invoice uploads, and the
    // checked ranges must not follow it to someone else.
    final toOrg = dtTo;
    dtErr = '';
    creatingTransfer = true;
    _notify();

    try {
      // Same deferred upload as the admin flow — see createTransfer().
      final invoiceBytes = dtInvoiceBytes;
      final invoicePath = invoiceBytes == null
          ? null
          : await repository.uploadTransferInvoice(
              fromOrgId: orgId,
              toOrgId: toOrg,
              bytes: invoiceBytes,
              filename: dtInvoiceFilename,
            );
      final invoiceMeta = invoiceBytes == null
          ? null
          : _invoiceMetaLabel(invoiceBytes);

      final created = await repository.createTransferBatch(
        fromOrgId: orgId,
        toOrgId: toOrg,
        ranges: checked.ranges,
        invoicePath: invoicePath,
        invoiceMeta: invoiceMeta,
      );
      if (_disposed) return;
      creatingTransfer = false;
      final dealerName = dealers
          .where((d) => d.id == toOrg)
          .map((d) => d.name)
          .firstOrNull;
      final units = created.fold<int>(0, (sum, t) => sum + t.qty);
      dtTo = '';
      dtRanges = [RangeDraft()];
      dtInvoiceBytes = null;
      dtInvoiceFilename = '';
      dtInvoiceErr = '';
      // Saved already; a failed reload must not read as a failed sale.
      try {
        await refreshStock();
        transfers = await repository.transfersFrom(orgId);
      } on RepositoryException {
        // The live reload or the next screen visit catches up.
      }
      unawaited(_reloadFaultyOwed());
      flash(
        'Sent $units ${units == 1 ? 'unit' : 'units'} to '
        '${dealerName ?? 'dealer'} · now in their stock',
      );
      go('dStock');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      creatingTransfer = false;
      dtErr = e.message;
      _notify();
    }
  }

  // ---- dealer: sell flow ------------------------------------------------------
  String sSerial = '',
      sName = '',
      sMobile = '',
      sInvoice = '',
      sInvoiceMeta = '',
      sState = '',
      sCity = '',
      sErr = '',
      sInvErr = '';
  int sWarranty = 12;
  bool saving = false;

  /// The invoice photo just attached, for its preview. [sInvoice] is where it
  /// was uploaded; after an app restart only that path is left.
  Uint8List? sInvoiceBytes;
  bool sInvAttaching = false;

  /// Which tile the photo being attached came from, so the spinner shows on
  /// the one that was tapped.
  bool sInvFromGallery = false;

  /// Farmer's state; picking another one clears a city from the old state.
  void setSState(String v) {
    if (v == sState) return;
    sState = v;
    sCity = '';
    notifyListeners();
  }

  void setSCity(String v) {
    sCity = v;
    notifyListeners();
  }

  /// Result of the last completed ownership check, or null when the field is
  /// incomplete or a check is still running.
  SerialCheck? serialCheck;
  bool checkingSerial = false;

  /// Why the step-1 serial check itself failed (offline, timeout) — as
  /// opposed to [sMsg], which is the check's answer about the serial.
  String sCheckErr = '';

  /// Guards against an earlier, slower check overwriting a later one when the
  /// user keeps typing.
  int _serialCheckSeq = 0;

  void setSSerial(String v) {
    sSerial = v;
    serialCheck = null;
    // A check still running for the previous text must not land on this one.
    _serialCheckSeq++;
    checkingSerial = false;
    sCheckErr = '';
    sErr = '';
    _notify();
    if (v.length == 8) unawaited(_runSerialCheck(v));
  }

  Future<void> _runSerialCheck(String serial) async {
    final seq = ++_serialCheckSeq;
    checkingSerial = true;
    _notify();

    try {
      final result = await repository.checkSerial(serial, orgId: orgId);
      // A newer keystroke already started its own check — drop this result.
      if (_disposed || seq != _serialCheckSeq) return;
      serialCheck = result;
    } on RepositoryException catch (e) {
      if (_disposed || seq != _serialCheckSeq) return;
      serialCheck = null;
      sCheckErr = e.message;
    } finally {
      if (!_disposed && seq == _serialCheckSeq) {
        checkingSerial = false;
        _notify();
      }
    }
  }

  void setSName(String v) {
    sName = v;
    sErr = '';
    notifyListeners();
  }

  void setSMobile(String v) {
    sMobile = v;
    sErr = '';
    notifyListeners();
  }

  void setSWarranty(int months) {
    sWarranty = months;
    notifyListeners();
  }

  void pickStockSerial(String s) => setSSerial(s);

  bool get sLen => sSerial.length == 8;

  /// Serial is confirmed sellable by the backend.
  bool get sIn => serialCheck?.sellable ?? false;

  /// Serial was checked and came back unsellable.
  bool get sBad => serialCheck != null && !serialCheck!.sellable;

  /// Why it cannot be sold — the already-sold message names the buyer and date
  /// from the actual sale row.
  String get sMsg => serialCheck?.problemMessage ?? '';

  /// Model and batch of the checked pump, shown in the green confirmation card.
  String get sModelLabel => serialCheck?.pump?.modelLabel ?? '—';
  String get sBatchLabel => serialCheck?.pump?.batch ?? '—';
  String get sReceivedLabel {
    final on = serialCheck?.pump?.receivedOn;
    return on == null ? '—' : formatLongDate(on);
  }

  // A dash, never sample data: these back the review and "Sale recorded"
  // cards, which can be reached with an empty form (back from the done
  // screen, or a restored session) and must not show a made-up customer.
  String get sSerialShown => sSerial.isNotEmpty ? sSerial : '—';
  String get sNameShown => sName.isNotEmpty ? sName : '—';
  String get sMobileShown => sMobile.isNotEmpty ? sMobile : '—';

  /// Warranty expiry for the currently selected term, from today.
  String get sEnd => formatLongDate(addMonths(DateTime.now(), sWarranty));

  /// Mirrors `sNameBorder` / `sMobileBorder`: each field turns red only when a
  /// submit failed *and* that specific field is the invalid one.
  bool get sNameError => sErr.isNotEmpty && sName.trim().isEmpty;
  bool get sMobileError => sErr.isNotEmpty && !isValidMobile(sMobile);

  void toSell2() {
    // The button is only enabled once the backend has confirmed the serial is
    // in this dealer's stock, so this is a guard rather than a validation.
    if (!sIn) {
      _notify();
      return;
    }
    go('lSell2');
  }

  void toSell3() {
    if (sName.trim().isEmpty) {
      sErr = 'Farmer name is required — the warranty is registered against it.';
      notifyListeners();
      return;
    }
    if (!isValidMobile(sMobile)) {
      sErr = 'Enter the farmer’s 10-digit mobile number.';
      notifyListeners();
      return;
    }
    sErr = '';
    go('lSell3');
  }

  Future<void> _attachSaleInvoice(ImageSource source) async {
    sInvErr = '';
    sInvFromGallery = source == ImageSource.gallery;
    sInvAttaching = true;
    _notify();
    try {
      final result = await _pickAndCompress(source);
      if (result == null) {
        sInvAttaching = false;
        _notify();
        return;
      }
      await attachInvoiceBytes(result.bytes, filename: result.filename);
    } catch (e) {
      if (_disposed) return;
      sInvAttaching = false;
      sInvErr = _photoError(e);
      _notify();
    }
  }

  /// Takes the invoice photo with the camera.
  Future<void> attachPhoto() => _attachSaleInvoice(ImageSource.camera);

  /// Picks the invoice photo from the gallery (a file chooser on the web).
  Future<void> attachFromGallery() => _attachSaleInvoice(ImageSource.gallery);

  /// Uploads an invoice photo and attaches it to the sale being recorded.
  /// The pickers above end here; tests call it with bytes directly.
  Future<void> attachInvoiceBytes(
    Uint8List bytes, {
    String filename = 'invoice.jpg',
  }) async {
    sInvErr = '';
    sInvAttaching = true;
    _notify();
    try {
      final path = await repository.uploadFile(
        orgId: orgId,
        kind: 'sale-invoices',
        bytes: bytes,
        filename: filename,
      );
      if (_disposed) return;
      sInvoice = path;
      sInvoiceBytes = bytes;
      sInvoiceMeta = _invoiceMetaLabel(bytes);
    } on RepositoryException catch (e) {
      if (_disposed) return;
      sInvErr = e.message;
    }
    sInvAttaching = false;
    _notify();
  }

  void clearInvoice() {
    sInvoice = '';
    sInvoiceMeta = '';
    sInvoiceBytes = null;
    notifyListeners();
  }

  /// The sale that was just written — backs the confirmation screen.
  SaleRecord? lastSale;

  Future<void> completeSale() async {
    if (sInvoice.isEmpty) {
      sInvErr = 'An invoice photo is required before the sale can be saved.';
      _notify();
      return;
    }
    sInvErr = '';
    saving = true;
    _notify();
    final session = _sessionSeq;

    try {
      final sale = await repository.recordSale(
        serial: sSerial,
        orgId: orgId,
        farmerName: sName,
        farmerMobile: sMobile,
        warrantyMonths: sWarranty,
        invoicePath: sInvoice,
        invoiceMeta: sInvoiceMeta,
        farmerState: sState.isEmpty ? null : sState,
        farmerCity: sCity.trim().isEmpty ? null : sCity.trim(),
      );
      // Signed out meanwhile: the next user must not land on this sale.
      if (_disposed || session != _sessionSeq) return;
      lastSale = sale;
      saving = false;
      // Newest first, so the home screen's recent sales show it straight away.
      mySales = [sale, ...mySales.where((x) => x.id != sale.id)];
      // The done screen reads the stored sale; the form itself starts clean
      // for the next one, wherever the dealer goes from here.
      _clearSaleForm();
      // The serial has left stock — refresh so the stock screen and the
      // pick-from-stock chips no longer offer it.
      unawaited(refreshStock());
      go('lSellDone');
      // The sale is saved: a back press from the done screen must not land
      // on the now-empty form steps, so they leave the stack.
      history.removeWhere(_sellSteps.contains);
    } on RepositoryException catch (e) {
      if (_disposed || session != _sessionSeq) return;
      saving = false;
      sInvErr = e.message;
      // Re-check so step 1 shows the real reason if the user goes back.
      if (sSerial.length == 8) unawaited(_runSerialCheck(sSerial));
      _notify();
    }
  }

  // Confirmation-screen values. These read back from the persisted row when
  // there is one, so the warranty card shows what was actually stored (the
  // server sets the sale date and expiry) rather than what was typed.
  String get saleSerialShown => lastSale?.serial ?? sSerialShown;
  String get saleFarmerShown => lastSale?.farmerName ?? sNameShown;
  String get saleMobileShown => lastSale?.farmerMobile ?? sMobileShown;
  int get saleMonthsShown => lastSale?.warrantyMonths ?? sWarranty;
  String get saleWarrantyEndShown => lastSale?.warrantyEndLabel ?? sEnd;

  void _clearSaleForm() {
    sSerial = '';
    sName = '';
    sMobile = '';
    sInvoice = '';
    sInvoiceMeta = '';
    sInvoiceBytes = null;
    sState = '';
    sCity = '';
    sErr = '';
    sInvErr = '';
    sWarranty = 12;
    serialCheck = null;
    sCheckErr = '';
  }

  /// Resets the sell flow so the next sale starts clean.
  void startNewSale() {
    _clearSaleForm();
    lastSale = null;
    go('lSell1');
    // The finished sale's card is not somewhere to go back to.
    history.removeWhere(_sellSteps.contains);
  }

  static const _sellSteps = {'lSell1', 'lSell2', 'lSell3', 'lSellDone'};

  // ---- dealer: replace flow ---------------------------------------------------
  String rSerial = '', rReason = '', rNew = '', rErr = '';

  /// Warranty record for the serial being replaced.
  SerialTrace? rTrace;
  bool rChecking = false;
  bool replacing = false;
  int _replaceCheckSeq = 0;

  void setRSerial(String v) {
    rSerial = v;
    rTrace = null;
    _replaceCheckSeq++;
    rChecking = false;
    rErr = '';
    _notify();
    if (v.length == 8) unawaited(_checkReplaceSerial(v));
  }

  Future<void> _checkReplaceSerial(String serial) async {
    final seq = ++_replaceCheckSeq;
    rChecking = true;
    _notify();

    try {
      final result = await repository.traceSerial(serial);
      if (_disposed || seq != _replaceCheckSeq) return;
      rTrace = result;
    } on RepositoryException catch (e) {
      if (_disposed || seq != _replaceCheckSeq) return;
      // Left unset: a network failure is not proof the dealer didn't sell it.
      rTrace = null;
      rErr = e.message;
    } finally {
      if (!_disposed && seq == _replaceCheckSeq) {
        rChecking = false;
        _notify();
      }
    }
  }

  void setRReason(String v) {
    rReason = v;
    notifyListeners();
  }

  /// Trace for the replacement serial, typed in by hand on step 2.
  SerialTrace? rNewTrace;
  bool rNewChecking = false;
  int _rNewCheckSeq = 0;

  void setRNew(String v) {
    rNew = v;
    rNewTrace = null;
    _rNewCheckSeq++;
    rNewChecking = false;
    rErr = '';
    _notify();
    if (isValidSerial(v)) unawaited(_checkRNewSerial(v.trim()));
  }

  Future<void> _checkRNewSerial(String serial) async {
    final seq = ++_rNewCheckSeq;
    rNewChecking = true;
    _notify();

    try {
      final result = await repository.traceSerial(serial);
      if (_disposed || seq != _rNewCheckSeq) return;
      rNewTrace = result;
    } on RepositoryException catch (e) {
      if (_disposed || seq != _rNewCheckSeq) return;
      // Left unset: a network failure is not proof the unit isn't in stock.
      rNewTrace = null;
      rErr = e.message;
    } finally {
      if (!_disposed && seq == _rNewCheckSeq) {
        rNewChecking = false;
        _notify();
      }
    }
  }

  /// Usable as a replacement: in this dealer's own stock, and not the unit
  /// being swapped out.
  bool get rNewFound =>
      rNewTrace != null &&
      rNewTrace!.exists &&
      rNewTrace!.pump?.ownerOrgId == orgId &&
      rNewTrace!.pump?.status == PumpStatus.inStock &&
      rNewTrace!.serial != rSerial;

  bool get rNewMissing => rNewTrace != null && !rNewFound;

  /// Replaceable only when this dealer sold it and the cover is still live.
  bool get rFound =>
      (rTrace?.isSold ?? false) &&
      rTrace!.soldBy(orgId) &&
      rTrace!.warrantyActive &&
      // A unit already swapped out keeps pointing at the cover it handed on,
      // but it is not the unit the farmer has any more.
      !rTrace!.isReplaced &&
      // One replacement per sale: a unit that is itself one is final.
      !rTrace!.isReplacement;

  bool get rMissing => rTrace != null && !rFound;

  /// Why [rMissing] — an expired or already-swapped unit used to be told it
  /// was never sold by this shop.
  String get rMissingMessage {
    final t = rTrace;
    if (t != null && t.isSold && t.soldBy(orgId)) {
      if (t.isReplaced) {
        return 'This unit has already been swapped out under warranty.';
      }
      if (t.isReplacement) {
        return 'This unit is already a warranty replacement for '
            '${t.replacedFrom}. A sale can be replaced only once.';
      }
      if (!t.warrantyActive) {
        return 'The warranty on this unit has ended, so it can no longer be replaced.';
      }
    }
    return 'No sale found for this serial under your shop. Only the selling dealer can replace a unit.';
  }

  String get rSerialShown =>
      rSerial.isNotEmpty ? rSerial : lastReplace?.old ?? '—';
  String get rNewShown => rNew.isNotEmpty ? rNew : lastReplace?.fresh ?? '—';

  /// The date the swapped-in unit inherits — no new warranty period starts.
  String get rWarrantyEndShown =>
      rTrace?.sale?.warrantyEndLabel ?? lastReplace?.end ?? '—';

  /// The swap just confirmed, for the done screen once the forms are clear.
  ({String old, String fresh, String end})? lastReplace;

  /// Enters the replace flow with the serial already filled in, from a sale
  /// row or a warranty check.
  void startReplace(String serial) {
    rNew = '';
    rNewTrace = null;
    rErr = '';
    setRSerial(serial);
    go('lRep1');
  }

  void toRep2() {
    if (!rFound) return;
    go('lRep2');
  }

  Future<void> doReplace() async {
    if (rNew.isEmpty) {
      rErr = 'Enter a replacement serial from your stock.';
      _notify();
      return;
    }
    if (replacing) return;

    rErr = '';
    replacing = true;
    _notify();
    final session = _sessionSeq;

    // Step 1 checks this too, but a restored session can open on step 2.
    if (rTrace == null) await _checkReplaceSerial(rSerial);
    if (_disposed || session != _sessionSeq) return;
    if (!rFound) {
      replacing = false;
      if (rMissing) {
        rErr = rMissingMessage;
      } else if (rErr.isEmpty) {
        rErr = "Couldn't check the damaged unit. Try again.";
      }
      _notify();
      return;
    }

    try {
      var moved = await repository.replaceUnit(
        orgId: orgId,
        damagedSerial: rSerial,
        replacementSerial: rNew,
      );
      if (_disposed) return;
      // The swap is saved. `replacing` stays set until the done screen, so a
      // second tap cannot submit it again while the lists below reload.
      // The swapped-out unit is now held as damaged and the replacement has
      // left stock, so both lists change. A failed reload is not a failed
      // swap: it must not put the form back up inviting a retry.
      try {
        await refreshStock();
        final held = await repository.damagedHeldBy(orgId);
        final options = await repository.replacementOptions(orgId);
        // The swap's own answer leaves out the dealer's name.
        moved = await repository.saleForSerial(rNew) ?? moved;
        if (_disposed || session != _sessionSeq) return;
        damagedHeld = held;
        replacementOptions = options;
      } on RepositoryException {
        // The next screen visit refreshes these again.
      }
      if (_disposed || session != _sessionSeq) return;
      replacing = false;
      // The sale now belongs to the new unit. Without this, going back to the
      // sale the swap started from still showed the old serial as covered.
      mySales = [for (final x in mySales) x.id == moved.id ? moved : x];
      if (selectedSale?.id == moved.id) selectedSale = moved;
      // Replaces any full load that began before the swap was saved.
      if (_salesListOpen) unawaited(loadAllSales());
      lastReplace = (
        old: rSerial,
        fresh: rNew,
        end: rTrace?.sale?.warrantyEndLabel ?? '—',
      );
      // Clear the replace form and the warranty check it started from.
      rSerial = '';
      rNew = '';
      rTrace = null;
      rNewTrace = null;
      lookup = '';
      trace = null;
      go('lRepDone');
      history.removeWhere(const {'lRep1', 'lRep2'}.contains);
    } on RepositoryException catch (e) {
      if (_disposed || session != _sessionSeq) return;
      replacing = false;
      rErr = e.message;
      _notify();
    }
  }

  // ---- dealer/distributor: return faulty units up the chain -----------------
  //
  // A dealer returns swapped-out units to its distributor; a distributor
  // returns them to admin. No approval step, and no fault description — the
  // unit itself is the evidence, with an optional photo.

  /// Faulty units picked for the next return.
  Set<String> retSelected = {};
  Uint8List? retPhotoBytes;
  String retPhotoFilename = '';
  bool retAttaching = false;
  String retErr = '';
  bool returning = false;

  /// Who the units go to: the distributor for a dealer, Admin for a
  /// distributor.
  String get returnTargetLabel =>
      orgRole == OrgRole.distributor ? 'Admin' : 'your distributor';

  void toggleReturnSerial(String serial) {
    if (!retSelected.remove(serial)) retSelected.add(serial);
    retSelected = {...retSelected};
    retErr = '';
    notifyListeners();
  }

  void selectAllReturns() {
    final all = damagedHeld.map((u) => u.serial).toSet();
    retSelected = retSelected.length == all.length ? {} : all;
    retErr = '';
    notifyListeners();
  }

  Future<void> _attachReturnPhoto(ImageSource source) async {
    retErr = '';
    retAttaching = true;
    _notify();
    try {
      final result = await _pickAndCompress(source, title: 'Crop photo');
      retAttaching = false;
      if (result != null) {
        retPhotoBytes = result.bytes;
        retPhotoFilename = result.filename;
      }
      _notify();
    } catch (e) {
      retAttaching = false;
      retErr = _photoError(e);
      _notify();
    }
  }

  Future<void> attachReturnPhoto() => _attachReturnPhoto(ImageSource.camera);
  Future<void> attachReturnFromGallery() =>
      _attachReturnPhoto(ImageSource.gallery);

  void clearReturnPhoto() {
    retPhotoBytes = null;
    retPhotoFilename = '';
    notifyListeners();
  }

  String get retPhotoMeta =>
      retPhotoBytes == null ? '' : _invoiceMetaLabel(retPhotoBytes!);

  /// What the confirmation screen shows after a faulty-unit return.
  List<String> retDoneSerials = const [];
  String retDoneTo = '';

  /// Clears the return form, as after a successful return.
  void _resetReturnForm() {
    retSelected = {};
    retPhotoBytes = null;
    retPhotoFilename = '';
    retErr = '';
  }

  Future<void> submitFaultyReturn() async {
    final serials =
        retSelected.where((s) => damagedHeld.any((u) => u.serial == s)).toList()
          ..sort();
    if (serials.isEmpty) {
      retErr = 'Pick the faulty units you are returning.';
      _notify();
      return;
    }
    if (returning) return;

    retErr = '';
    returning = true;
    _notify();

    try {
      final photo = retPhotoBytes;
      final photoPath = photo == null
          ? null
          : await repository.uploadFile(
              orgId: orgId,
              kind: 'returns',
              bytes: photo,
              filename: retPhotoFilename.isEmpty
                  ? 'faulty.jpg'
                  : retPhotoFilename,
            );
      final created = await repository.returnFaulty(
        orgId: orgId,
        serials: serials,
        evidencePath: photoPath,
      );
      if (_disposed) return;
      returning = false;
      _resetReturnForm();
      // Saved already; a failed reload must not read as a failed return.
      try {
        damagedHeld = await repository.damagedHeldBy(orgId);
        returns = await repository.returnsFor(orgId: orgId, role: orgRole);
      } on RepositoryException {
        // The live reload or the next screen visit catches up.
      }
      retDoneSerials = created.map((r) => r.serial).toList()..sort();
      retDoneTo = created.firstOrNull?.toName ?? returnTargetLabel;
      go(orgRole == OrgRole.distributor ? 'dReturnDone' : 'lReturnDone');
      // Back from the confirmation should not land on the emptied form.
      history.removeWhere(const {'dReturnNew', 'lReturnNew'}.contains);
      _notify();
    } on RepositoryException catch (e) {
      if (_disposed) return;
      returning = false;
      retErr = e.message;
      _notify();
    }
  }

  // ---- admin: product types ---------------------------------------------------
  List<ProductType> productTypes = const [];

  ProductType? productTypeByCode(String? code) =>
      productTypes.where((t) => t.code == code).firstOrNull;

  Future<void> _reloadProductTypes() async {
    try {
      final list = await repository.productTypes();
      if (_disposed) return;
      productTypes = list;
      _notify();
    } on RepositoryException {
      // The list keeps its last copy; the next navigation retries.
    }
  }

  /// Creates a product type, or updates the one with [code]. Returns an error
  /// message for the form, or null on success.
  Future<String?> saveProductType({
    String? code,
    required String label,
    double? hp,
    int? stages,
  }) async {
    try {
      if (code == null) {
        await repository.createProductType(
          label: label,
          hp: hp,
          stages: stages,
        );
      } else {
        await repository.updateProductType(
          code: code,
          label: label,
          hp: hp,
          stages: stages,
        );
      }
      await _reloadProductTypes();
      flash(code == null ? '$label added' : '$label updated');
      return null;
    } on RepositoryException catch (e) {
      return e.message;
    }
  }

  Future<void> deleteProductType(String code) async {
    final label = productTypeByCode(code)?.label ?? 'Product type';
    try {
      await repository.deleteProductType(code);
      await _reloadProductTypes();
      flash('$label deleted');
    } on RepositoryException catch (e) {
      flash(e.message, duration: const Duration(seconds: 4));
    }
  }

  // ---- stock ------------------------------------------------------------------------
  /// On-hand stock for [orgId]. Null until the first load completes.
  StockSnapshot? stock;
  bool loadingStock = false;
  String stockError = '';

  /// Design toggle on the dealer stock screen for previewing the empty state.
  /// It masks the loaded data rather than replacing it, so flipping it back
  /// does not need another round trip.
  bool stockEmpty = false;

  void toggleStockEmpty() {
    stockEmpty = !stockEmpty;
    _notify();
  }

  /// Invalidates in-flight stock loads. Without this a load started for one
  /// session can land after a sign-out or a role change and repopulate the
  /// screen with the previous organization's stock.
  int _stockSeq = 0;

  Future<void> refreshStock() async {
    final seq = ++_stockSeq;
    loadingStock = true;
    stockError = '';
    _notify();

    try {
      final snapshot = await repository.stockFor(orgId);
      if (_disposed || seq != _stockSeq) return;
      stock = snapshot;
    } on RepositoryException catch (e) {
      if (_disposed || seq != _stockSeq) return;
      stockError = e.message;
    } finally {
      if (!_disposed && seq == _stockSeq) {
        loadingStock = false;
        _notify();
      }
    }
  }

  /// Sellable serials on hand, honouring the empty-state preview toggle.
  int get stockCount => stockEmpty ? 0 : (stock?.total ?? 0);

  /// On-hand units per product type, for the breakdown chips.
  List<StockByModel> get stockByModel =>
      stockEmpty ? const [] : (stock?.byModel ?? const []);

  List<StockRange> get stockRanges =>
      stockEmpty ? const [] : (stock?.ranges ?? const []);

  /// The subset of serials offered as pick-from-stock chips.
  List<String> get stockSerials =>
      stockEmpty ? const [] : (stock?.serials ?? const []);

  /// Most serial chips a search offers at once.
  static const _serialMatchCap = 40;

  StockSnapshot? _matchStock;
  String _matchQuery = '';
  ({List<String> serials, int total}) _matches = (serials: const [], total: 0);

  /// Units in stock whose serial contains the digits typed on the sell form.
  ///
  /// Read off [stockRanges], which cover all the stock; [stockByModel] only
  /// carries the first few serials of each type, so searching those missed
  /// units the dealer was holding.
  ({List<String> serials, int total}) get stockSerialMatches {
    final query = sSerial.trim();
    final current = stockEmpty ? null : stock;
    if (current == null || query.isEmpty) {
      return (serials: const [], total: 0);
    }
    if (identical(current, _matchStock) && query == _matchQuery) {
      return _matches;
    }
    final found = <String>[];
    var total = 0;
    for (final range in current.ranges) {
      final from = int.tryParse(range.start), to = int.tryParse(range.end);
      if (from == null || to == null) continue;
      for (var n = from; n <= to; n++) {
        final serial = n.toString().padLeft(range.start.length, '0');
        if (!serial.contains(query)) continue;
        total++;
        found.add(serial);
      }
    }
    found.sort();
    _matchStock = current;
    _matchQuery = query;
    return _matches = (
      serials: found.take(_serialMatchCap).toList(),
      total: total,
    );
  }

  /// Serials held beyond the ones listed as chips ("+ 38 more serials").
  int get stockRemaining => stockEmpty ? 0 : (stock?.remaining ?? 0);

  /// True once loaded and genuinely holding nothing.
  bool get stockIsEmpty => stockCount == 0;

  // ---- loaded data ------------------------------------------------------------------
  // Everything below is populated by [bootstrap] and kept fresh by [go] and by
  // the write actions. Defaults are empty rather than null so screens render
  // their empty state instead of crashing before the first load lands.

  DashboardMetrics metrics = const DashboardMetrics.empty();
  List<TransferRecord> transfers = const [];

  /// Transfers this org received — backs the read-only "Incoming stock"
  /// screens (distributor and dealer).
  List<TransferRecord> incomingTransfers = const [];
  List<ReturnRecord> returns = const [];
  List<SaleRecord> mySales = const [];
  List<SaleRecord> networkSales = const [];
  List<OrgSummary> distributors = const [];
  List<OrgSummary> dealers = const [];
  List<NotificationRecord> notifications = const [];

  /// Drives the bell badge. It used to be hardcoded `true` on two dashboards
  /// and absent on the third, so it carried no information at all.
  int get unreadNotifications => notifications.where((n) => n.isUnread).length;

  bool get hasUnreadNotifications => unreadNotifications > 0;
  List<HeldUnit> damagedHeld = const [];
  List<HeldUnit> replacementOptions = const [];
  List<MonthlySales> salesChart = const [];

  /// Rows the detail screens render. Set by the list row that was tapped.
  TransferRecord? selectedTransfer;
  ReturnRecord? selectedReturn;
  OrgSummary? selectedOrg;
  SaleRecord? selectedSale;

  bool loading = false;
  String loadError = '';

  OrgRole get orgRole => user?.role ?? _roleFromUiKey(role);

  static OrgRole _roleFromUiKey(String key) => switch (key) {
    'admin' => OrgRole.admin,
    'dist' => OrgRole.distributor,
    _ => OrgRole.dealer,
  };

  /// Guards every bulk load the same way [_stockSeq] guards stock: a load
  /// started for one session must not land after the user has switched roles
  /// or signed out.
  int _loadSeq = 0;

  /// Bumped on sign-out; see [_refreshFor].
  int _sessionSeq = 0;

  /// Loads everything the current session can see, in parallel. Called once on
  /// construction and again after sign-in; [go] then refreshes the narrower
  /// slice each screen needs.
  // ---- notification links ------------------------------------------------

  /// The screen a notification's role-neutral [link] opens for this user, or
  /// null when it has none.
  String? screenForLink(String? link) => switch ((link, orgRole)) {
    ('incoming', OrgRole.distributor) => 'dIncoming',
    ('incoming', OrgRole.dealer) => 'lIncoming',
    ('incoming', OrgRole.admin) => 'aTransfers',
    ('faulty' || 'returns', OrgRole.admin) => 'aReturns',
    ('faulty' || 'returns', OrgRole.distributor) => 'dReturnNew',
    ('faulty' || 'returns', OrgRole.dealer) => 'lSales',
    ('sales', OrgRole.admin) => 'aSales',
    ('sales', OrgRole.distributor) => 'dSales',
    ('sales', OrgRole.dealer) => 'lSales',
    _ => null,
  };

  /// Opens what a tapped notification is about: from the list, or from a
  /// push notification ([fromPush]), where a link-less one opens the list.
  void openNotificationLink(String? link, {bool fromPush = false}) {
    if (user == null) return;
    final target = screenForLink(link);
    if (target != null) {
      go(target, asRoot: fromPush);
    } else if (fromPush) {
      go('${role.substring(0, 1)}Notif', asRoot: true);
    }
  }

  // ---- live updates --------------------------------------------------------
  //
  // Any change another user makes (stock sent, a sale, a return, a
  // notification) arrives over the repository's change stream; the data on
  // screen is reloaded quietly, so nobody has to reopen the app to see it.

  StreamSubscription<void>? _liveSub;
  Timer? _liveDebounce;

  void _startLiveUpdates() {
    if (_liveSub != null || _disposed) return;
    _liveSub = repository.changes.listen((_) {
      // A single sale touches several tables; fold the burst into one reload.
      _liveDebounce?.cancel();
      _liveDebounce = Timer(const Duration(milliseconds: 700), () {
        if (_disposed || user == null || loading) return;
        unawaited(bootstrap(silent: true));
      });
    });
  }

  void _stopLiveUpdates() {
    _liveDebounce?.cancel();
    _liveDebounce = null;
    unawaited(_liveSub?.cancel());
    _liveSub = null;
  }

  /// Loads everything the signed-in org's screens show. [silent] is the live
  /// reload: no loading shimmer, and a failure keeps what is on screen.
  Future<void> bootstrap({bool silent = false}) async {
    final seq = ++_loadSeq;
    final scopedOrg = orgId;
    final scopedRole = orgRole;

    if (!silent) {
      loading = true;
      loadError = '';
      _notify();
    }
    _startLiveUpdates();

    try {
      final results = await Future.wait([
        repository.metrics(orgId: scopedOrg, role: scopedRole),
        repository.stockFor(scopedOrg),
        repository.transfersFrom(scopedOrg),
        repository.returnsFor(orgId: scopedOrg, role: scopedRole),
        repository.salesFor(scopedOrg),
        repository.networkSales(orgId: scopedOrg, role: scopedRole),
        repository.notificationsFor(orgId: scopedOrg, role: scopedRole),
        repository.directory(OrgRole.distributor),
        repository.directory(OrgRole.dealer),
        repository.damagedHeldBy(scopedOrg),
        repository.replacementOptions(scopedOrg),
        repository.organization(scopedOrg),
        repository.salesByMonth(orgId: scopedOrg, role: scopedRole),
        repository.transfersTo(scopedOrg),
        repository.productTypes(),
        repository.faultyOwed(scopedOrg),
        scopedRole == OrgRole.distributor
            ? repository.replacementsReady(scopedOrg)
            : Future.value(const <ReplacementsReady>[]),
        _loadFaultyPending(scopedOrg, scopedRole),
        _loadReplacementUnits(scopedOrg, scopedRole),
      ]);

      if (_disposed || seq != _loadSeq) return;

      metrics = results[0] as DashboardMetrics;
      stock = results[1] as StockSnapshot;
      transfers = results[2] as List<TransferRecord>;
      returns = results[3] as List<ReturnRecord>;
      // These are only the latest sales. An open sales list holds all of them,
      // so it keeps its rows and is reloaded in full below.
      final listed = _salesListOpen && scopedRole != OrgRole.distributor;
      if (!listed || scopedRole != OrgRole.dealer || mySales.isEmpty) {
        mySales = results[4] as List<SaleRecord>;
      }
      if (!listed || scopedRole != OrgRole.admin || networkSales.isEmpty) {
        networkSales = results[5] as List<SaleRecord>;
      }
      notifications = results[6] as List<NotificationRecord>;
      distributors = results[7] as List<OrgSummary>;
      dealers = results[8] as List<OrgSummary>;
      damagedHeld = results[9] as List<HeldUnit>;
      replacementOptions = results[10] as List<HeldUnit>;
      myOrg = results[11] as Organization?;
      // The signed-in user carries its own copy of the org name (used for the
      // header when no personal name is set). Someone else renaming this org
      // arrives here through the live reload, so keep that copy in step.
      final freshOrg = myOrg;
      final u = user;
      if (freshOrg != null &&
          u != null &&
          freshOrg.id == u.orgId &&
          freshOrg.name != u.orgName) {
        user = u.copyWith(orgName: freshOrg.name);
      }
      salesChart = results[12] as List<MonthlySales>;
      incomingTransfers = results[13] as List<TransferRecord>;
      productTypes = results[14] as List<ProductType>;
      faultyOwed = results[15] as List<FaultyOwed>;
      replacementsReady = results[16] as List<ReplacementsReady>;
      faultyPending = results[17] as List<FaultyPending>;
      replacementUnits = results[18] as List<ReplacementUnit>?;

      if (listed) {
        final all = loadAllSales();
        // A restored session may have an older sale open; it has to be loaded
        // before it can be found again.
        if (!silent && _pendingSelection != null) {
          await all;
          if (_disposed || seq != _loadSeq) return;
        }
      }

      if (silent) {
        _refreshSelections();
      } else {
        _applyDefaultSelections();
      }
    } on RepositoryException catch (e) {
      if (_disposed || seq != _loadSeq) return;
      if (!silent) loadError = e.message;
    } finally {
      if (!_disposed && seq == _loadSeq) {
        loading = false;
        _notify();
      }
    }
  }

  /// After a live reload, swaps each open detail for its fresh copy, so a
  /// detail screen shows the same row's new state.
  void _refreshSelections() {
    T? fresh<T>(T? current, Iterable<T> rows, String Function(T) id) {
      if (current == null) return null;
      final key = id(current);
      for (final row in rows) {
        if (id(row) == key) return row;
      }
      return current;
    }

    selectedTransfer = fresh(selectedTransfer, [
      ...transfers,
      ...incomingTransfers,
    ], (t) => t.id);
    selectedReturn = fresh(selectedReturn, returns, (r) => r.id);
    selectedSale = fresh(selectedSale, [
      ...networkSales,
      ...mySales,
    ], (x) => x.id);
    selectedOrg = fresh(selectedOrg, [
      ...distributors,
      ...dealers,
    ], (o) => o.id);
  }

  /// Detail screens are reachable directly (deep link, tab restore) without a
  /// list row having been tapped, so seed sensible defaults.
  void _applyDefaultSelections() {
    // A restored session names the exact rows the user was looking at. Those
    // are resolved first, and a row that no longer exists is reported rather
    // than quietly replaced by the defaults below — showing someone a
    // different transfer under the heading they left open is worse than
    // showing them nothing.
    if (_pendingSelection != null) {
      _resolveRestoredSelection();
      return;
    }

    selectedTransfer ??= transfers.isNotEmpty ? transfers.first : null;
    selectedReturn ??= returns.isNotEmpty ? returns.first : null;
    selectedOrg ??= distributors.isNotEmpty ? distributors.first : null;
    selectedSale ??= networkSales.isNotEmpty
        ? networkSales.first
        : (mySales.isNotEmpty ? mySales.first : null);
  }

  /// Refreshes just the data the screen being opened depends on, so lists are
  /// current without re-running the whole bootstrap on every navigation.
  Future<void> _refreshFor(String screen) async {
    final scopedOrg = orgId;
    final scopedRole = orgRole;
    // Every result is checked against the session it was asked for: a slow
    // response that lands after sign-out (or after someone else signed in)
    // is dropped rather than written over the new user's screens.
    final session = _sessionSeq;
    Future<T> guard<T>(Future<T> request) async {
      final result = await request;
      if (_disposed || session != _sessionSeq) throw const _StaleSession();
      return result;
    }

    Future<void> run(Future<void> Function() body) async {
      try {
        await body();
        if (!_disposed) _notify();
      } on _StaleSession {
        return;
      } on RepositoryException catch (e) {
        if (_disposed || session != _sessionSeq) return;
        loadError = e.message;
        _notify();
      }
    }

    switch (screen) {
      case 'aDash' || 'dDash' || 'lDash':
        await run(() async {
          metrics = await guard(
            repository.metrics(orgId: scopedOrg, role: scopedRole),
          );
          // The faulty-units card on the distributor and dealer homes.
          if (scopedRole != OrgRole.admin) {
            damagedHeld = await guard(repository.damagedHeldBy(scopedOrg));
          }
          faultyOwed = await guard(repository.faultyOwed(scopedOrg));
          faultyPending = await guard(
            _loadFaultyPending(scopedOrg, scopedRole),
          );
          if (scopedRole == OrgRole.distributor) {
            replacementsReady = await guard(
              repository.replacementsReady(scopedOrg),
            );
          }
        });
      case 'aTransfers':
        await run(() async {
          transfers = await guard(repository.transfersFrom(scopedOrg));
        });
      case 'dIncoming' || 'lIncoming':
        await run(() async {
          incomingTransfers = await guard(repository.transfersTo(scopedOrg));
        });
      case 'aReturns':
        await run(() async {
          returns = await guard(
            repository.returnsFor(orgId: scopedOrg, role: scopedRole),
          );
          faultyOwed = await guard(repository.faultyOwed(scopedOrg));
        });
      case 'aDist':
        await run(() async {
          distributors = await guard(repository.directory(OrgRole.distributor));
        });
      case 'dDealers' || 'dTransferNew':
        await run(() async {
          dealers = await guard(repository.directory(OrgRole.dealer));
        });
        if (screen == 'dTransferNew') {
          await Future.wait([
            _reloadProductTypes(),
            _reloadFaultyOwed(),
            refreshStock(),
          ]);
        }
      case 'aSales':
        unawaited(loadAllSales());
        await run(() async {
          // The "sales · last 6 months" chart lives on this screen now that
          // the reports/export screen it used to sit on is gone.
          salesChart = await guard(
            repository.salesByMonth(orgId: scopedOrg, role: scopedRole),
          );
        });
      case 'dSales':
        await run(() async {
          networkSales = await guard(
            repository.networkSales(orgId: scopedOrg, role: scopedRole),
          );
        });
      case 'lSales':
        await loadAllSales();
      case 'lStock' || 'dStock' || 'lSell1':
        await Future.wait([
          refreshStock(),
          // My stock marks the units Admin sent as replacements.
          if (screen == 'dStock')
            run(() async {
              replacementUnits = await guard(
                _loadReplacementUnits(scopedOrg, scopedRole),
              );
            }),
        ]);
      case 'aTypes':
        await _reloadProductTypes();
      case 'aTransferNew':
        await Future.wait([_reloadProductTypes(), _reloadFaultyOwed()]);
      case 'lRep2':
        await run(() async {
          replacementOptions = await guard(
            repository.replacementOptions(scopedOrg),
          );
        });
      case 'lReturnNew' || 'dReturnNew':
        await run(() async {
          damagedHeld = await guard(repository.damagedHeldBy(scopedOrg));
        });
      case 'aNotif' || 'dNotif' || 'lNotif':
        await run(() async {
          notifications = await guard(
            repository.notificationsFor(orgId: scopedOrg, role: scopedRole),
          );
          _notify();
          // Opening the list is what marks it read — that is the only signal
          // this app has, since there is no per-row tap target.
          if (notifications.any((n) => n.isUnread)) {
            notifications = await guard(
              repository.markNotificationsRead(
                orgId: scopedOrg,
                role: scopedRole,
              ),
            );
          }
        });
    }
  }

  // ---- restoration --------------------------------------------------------
  // Android kills backgrounded processes freely; before this the app came back
  // on the login screen with every half-typed form gone. What is persisted is
  // only what the user did — where they were, what they picked, what they
  // typed. Loaded data is not persisted; [bootstrap] re-fetches it, which also
  // keeps the saved-state Bundle far below Android's ~500 KB transaction limit.

  /// Selection ids read back from a restored payload, held until [bootstrap]
  /// has data to resolve them against.
  Map<String, String?>? _pendingSelection;

  /// Snapshot of the user-authored state. Paired with [restoreFrom].
  Map<String, dynamic> toRestorationMap() => {
    'screen': screen,
    'history': history,
    'role': role,
    'sel': {
      'transfer': selectedTransfer?.id,
      'return': selectedReturn?.id,
      'org': selectedOrg?.org.id,
      'sale': selectedSale?.id,
    },
    // Sell flow — the one that spans three screens and hurts most to lose.
    'sell': {
      'serial': sSerial,
      'name': sName,
      'mobile': sMobile,
      'warranty': sWarranty,
      'invoice': sInvoice,
      'invoiceMeta': sInvoiceMeta,
      'state': sState,
      'city': sCity,
    },
    'newDist': {
      'name': ndName,
      'mobile': ndMobile,
      'email': ndEmail,
      'place': ndPlace,
      'gst': ndGst,
    },
    'newDealer': {
      'name': ddName,
      'mobile': ddMobile,
      'email': ddEmail,
      'place': ddPlace,
      'gst': ddGst,
    },
    'transferNew': {
      'to': tTo,
      'ranges': [for (final r in tRanges) r.toMap()],
    },
    'dealerTransfer': {
      'to': dtTo,
      'ranges': [for (final r in dtRanges) r.toMap()],
    },
    'faultyReturn': {'serials': retSelected.toList()},
    'replace': {'serial': rSerial, 'reason': rReason, 'new': rNew},
    'lookup': lookup,
  };

  /// Reapplies a snapshot from [toRestorationMap].
  ///
  /// [signedIn] gates the screen: a restored payload must never put an
  /// unauthenticated app back on an in-app screen, so without a session the
  /// user lands on sign-in however deep they were.
  void restoreFrom(Map<String, dynamic> data, {required bool signedIn}) {
    Map<String, dynamic> sub(String key) =>
        (data[key] as Map?)?.cast<String, dynamic>() ?? const {};
    String str(Map<String, dynamic> m, String k) => m[k] as String? ?? '';

    role = data['role'] as String? ?? role;

    final sell = sub('sell');
    sSerial = str(sell, 'serial');
    sName = str(sell, 'name');
    sMobile = str(sell, 'mobile');
    sWarranty = sell['warranty'] as int? ?? 12;
    sInvoice = str(sell, 'invoice');
    sInvoiceMeta = str(sell, 'invoiceMeta');
    sState = str(sell, 'state');
    sCity = str(sell, 'city');

    final nd = sub('newDist');
    ndName = str(nd, 'name');
    ndMobile = str(nd, 'mobile');
    ndEmail = str(nd, 'email');
    ndPlace = str(nd, 'place');
    ndGst = str(nd, 'gst');

    final dd = sub('newDealer');
    ddName = str(dd, 'name');
    ddMobile = str(dd, 'mobile');
    ddEmail = str(dd, 'email');
    ddPlace = str(dd, 'place');
    ddGst = str(dd, 'gst');

    List<RangeDraft> ranges(Map<String, dynamic> m) {
      final list = (m['ranges'] as List?)
          ?.whereType<Map>()
          .map((r) => RangeDraft.fromMap(r.cast<String, dynamic>()))
          .toList();
      if (list != null && list.isNotEmpty) return _arranged(list);
      // Payloads saved before multi-range sales held one start/end pair.
      return [RangeDraft(start: str(m, 'start'), end: str(m, 'end'))];
    }

    final tn = sub('transferNew');
    tTo = str(tn, 'to');
    tRanges = ranges(tn);

    final dt = sub('dealerTransfer');
    dtTo = str(dt, 'to');
    dtRanges = ranges(dt);

    retSelected = ((sub('faultyReturn')['serials'] as List?) ?? const [])
        .whereType<String>()
        .toSet();

    final rep = sub('replace');
    rSerial = str(rep, 'serial');
    rReason = str(rep, 'reason');
    rNew = str(rep, 'new');

    lookup = data['lookup'] as String? ?? '';

    var restoredScreen = data['screen'] as String? ?? homeScreen;

    // The "organization created" confirmation is deliberately not persisted —
    // it reports a one-off outcome, and re-showing it after a relaunch would
    // claim an email had just been sent. Its fields are therefore always empty
    // here, so land on the list instead of a card full of blanks.
    if (restoredScreen == 'aDistDone') {
      restoredScreen = 'aDist';
    } else if (restoredScreen == 'dDealerDone') {
      restoredScreen = 'dDealers';
    }

    // `setPw` is deliberately *not* bounced the way the two screens above are.
    // Its session is a real one and the account behind it still has no
    // password, so dropping the user into the app would leave them unable to
    // sign in again once this session lapsed. The screen is where they need to
    // be, and the fields it collects are never persisted.

    if (signedIn) {
      screen = restoredScreen;
      history
        ..clear()
        ..addAll((data['history'] as List?)?.cast<String>() ?? const []);
      _pendingSelection = ((data['sel'] as Map?)?.cast<String, dynamic>() ?? {})
          .map((k, v) => MapEntry(k, v as String?));
    } else {
      screen = 'login';
      history.clear();
    }

    // The backend-confirmed checks behind the "Continue" buttons are derived,
    // not stored, so re-run them or the restored serial would look invalid.
    if (isValidSerial(sSerial)) unawaited(_runSerialCheck(sSerial));
    if (isValidSerial(rSerial)) unawaited(_checkReplaceSerial(rSerial));
    // Confirm swap waits on this check, so it must run again after a restore.
    if (isValidSerial(rNew)) unawaited(_checkRNewSerial(rNew.trim()));

    if (signedIn) {
      // The constructor's bootstrap ran before the session was known, so it
      // loaded the fallback org's data. Reload under the restored identity —
      // which is also what gives [_resolveRestoredSelection] its rows,
      // whether or not that first load has already landed.
      unawaited(bootstrap());
    }

    _notify();
  }

  /// Matches restored ids against the freshly loaded lists.
  void _resolveRestoredSelection() {
    final want = _pendingSelection ?? const {};
    _pendingSelection = null;

    T? byId<T>(String? id, List<T> source, String Function(T) idOf) {
      if (id == null || id.isEmpty) return null;
      for (final item in source) {
        if (idOf(item) == id) return item;
      }
      return null;
    }

    selectedTransfer = byId(want['transfer'], transfers, (t) => t.id);
    selectedReturn = byId(want['return'], returns, (r) => r.id);
    selectedOrg = byId(want['org'], [
      ...distributors,
      ...dealers,
    ], (o) => o.org.id);
    selectedSale = byId(want['sale'], [
      ...networkSales,
      ...mySales,
    ], (s) => s.id);

    // The row the user had open is gone (resolved, deleted, or no longer
    // visible to them). Send them back to the list rather than render a
    // different record in its place.
    const detailFor = {
      'aTransferDetail': ('transfer', 'aTransfers'),
      'dTransferDetail': ('transfer', 'dSales'),
      'aReturnDetail': ('return', 'aReturns'),
      'aDistDetail': ('org', 'aDist'),
      'lSaleDetail': ('sale', 'lSales'),
    };
    final open = detailFor[screen];
    if (open == null) return;

    final stillThere = switch (open.$1) {
      'transfer' => selectedTransfer != null,
      'return' => selectedReturn != null,
      'org' => selectedOrg != null,
      _ => selectedSale != null,
    };
    if (!stillThere) {
      flash('That record is no longer available.');
      go(open.$2, asRoot: true);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopLiveUpdates();
    _passwordWatch?.cancel();
    _toastTimer?.cancel();
    unawaited(_setupSub?.cancel());
    unawaited(_tokenRefreshSub?.cancel());
    super.dispose();
  }
}

/// Thrown inside [AppState._refreshFor] when a response belongs to a session
/// that has since ended.
class _StaleSession implements Exception {
  const _StaleSession();
}
