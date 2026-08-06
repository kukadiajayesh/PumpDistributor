import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/app_user.dart';
import '../models/metrics.dart';
import '../models/notification_record.dart';
import '../models/organization.dart';
import '../models/profile_view.dart';
import '../models/pump.dart';
import '../models/return_record.dart';
import '../models/sale_record.dart';
import '../models/stock.dart';
import '../models/trace.dart';
import '../models/transfer.dart';
import '../repositories/in_memory_pump_repository.dart';
import '../repositories/pump_repository.dart';
import '../services/auth_service.dart';
import '../util/dates.dart';
import '../util/format.dart';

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
  AppState({PumpRepository? repository, AuthService? auth})
    : repository = repository ?? InMemoryPumpRepository(),
      auth = auth ?? InMemoryAuthService() {
    // Warm everything the session can see straight away. Against the in-memory
    // repository this resolves in a microtask, so screens have real data by the
    // first frame; against Supabase the screens render their loading state
    // first and fill in as the queries land.
    unawaited(bootstrap());
  }

  final PumpRepository repository;
  final AuthService auth;

  bool _disposed = false;

  /// [ChangeNotifier.notifyListeners] throws after disposal, and several loads
  /// are in flight at any time, so every async completion routes through here.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ---- session ----------------------------------------------------------
  AppUser? user;

  /// Organization every repository call is scoped to. Falls back to the demo
  /// dealer so the app is browsable before sign-in, as it was before.
  String get orgId => user?.orgId ?? DemoOrgs.dealer;

  // ---- navigation -----------------------------------------------------
  String screen = 'login';
  final List<String> history = [];

  /// Which role's shell the app is in — drives the profile record and the
  /// bottom tab bar shown on role-neutral screens (`sysProfile`). Ported from
  /// the prototype's `role` state + `SECTION_ROLE(screen)`.
  String role = 'dealer';

  /// Role implied by a screen id: `a*` admin, `d*` distributor, `l*` dealer.
  /// Auth and `sys*` screens are role-neutral and keep the current role.
  static String? sectionRole(String screen) {
    if (screen.startsWith('sys')) return null;
    if (const ['login', 'forgot', 'sent'].contains(screen)) return null;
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
    'aDash', 'aTransfers', 'aDist', 'aReturns', 'aSales',
    'dDash', 'dIncoming', 'dStock', 'dDealers', 'dSales',
    'lDash', 'lSales', 'lStock', 'lLookup',
  };

  /// Navigates to [next]. Pass [asRoot] for tab switches and post-sign-out
  /// jumps, which clear the back stack instead of extending it.
  void go(String next, {bool asRoot = false}) {
    if (asRoot || rootScreens.contains(next)) {
      history.clear();
    } else {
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
  bool bioOn = false;
  String bioEmail = '';
  bool bioBusy = false;

  void setEmail(String v) {
    email = v;
    notifyListeners();
  }

  void setPw(String v) {
    pw = v;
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
      if (bioOn) bioEmail = email;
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
  }

  void toggleBio() {
    bioOn = !bioOn;
    bioEmail = bioOn ? (email.isNotEmpty ? email : 'dealer@saipump.in') : '';
    notifyListeners();
  }

  /// Biometric unlock. The device check itself is out of scope here, so this
  /// re-authenticates the remembered account against the backend.
  Future<void> bioLogin() async {
    if (bioBusy) return;
    bioBusy = true;
    authErr = '';
    _notify();

    try {
      final signedIn = await auth.signIn(
        email: bioEmail.isNotEmpty ? bioEmail : 'dealer@saipump.in',
        password: pw.isNotEmpty ? pw : InMemoryAuthService.demoPassword,
      );
      if (_disposed) return;
      _adoptSession(signedIn);
      bioBusy = false;
      go(signedIn.homeScreen);
    } on AuthFailure catch (e) {
      bioBusy = false;
      authErr = e.message;
      _notify();
    }
  }

  /// Clears the session and returns to sign-in (prototype's `signOut`).
  Future<void> signOut() async {
    email = '';
    pw = '';
    authErr = '';
    user = null;
    // Drop anything still loading for the session being ended.
    _stockSeq++;
    _serialCheckSeq++;
    _loadSeq++;
    stock = null;
    serialCheck = null;
    loadingStock = false;
    loading = false;
    metrics = const DashboardMetrics.empty();
    transfers = const [];
    incoming = const [];
    returns = const [];
    mySales = const [];
    networkSales = const [];
    distributors = const [];
    dealers = const [];
    notifications = const [];
    damagedHeld = const [];
    replacementOptions = const [];
    selectedTransfer = null;
    selectedReturn = null;
    selectedSale = null;
    selectedOrg = null;
    // Anything still on the stack belongs to the session being ended — leaving
    // it there let a back press re-enter the app with no user attached.
    history.clear();
    go('login', asRoot: true);
    await auth.signOut();
  }

  /// The organization the signed-in user acts for, once loaded.
  Organization? myOrg;

  /// Account record shown on the profile screen, built from the live session
  /// and metrics rather than a static table.
  ProfileView get profile =>
      ProfileView.from(user: user, org: myOrg, metrics: metrics);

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

  void setFpEmail(String v) {
    fpEmail = v;
    notifyListeners();
  }

  void sendReset() {
    final v = fpEmail.trim();
    if (!isValidEmail(v)) {
      fpErr = 'Enter the email address registered to your account.';
      notifyListeners();
      return;
    }
    fpErr = '';
    fpSent = v;
    go('sent');
  }

  String get fpEmailShown => fpSent.isNotEmpty ? fpSent : 'dealer@saipump.in';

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

  List<SaleRecord> get networkSalesFiltered => _filterSales(networkSales);
  List<SaleRecord> get mySalesFiltered => _filterSales(mySales);

  List<SaleRecord> _filterSales(List<SaleRecord> source) {
    final needle = q.trim().toLowerCase();
    if (needle.isEmpty) return source;
    return source
        .where(
          (s) =>
              s.serial.contains(needle) ||
              s.farmerName.toLowerCase().contains(needle) ||
              s.farmerMobile.replaceAll(' ', '').contains(needle.replaceAll(' ', '')) ||
              (s.dealerName ?? '').toLowerCase().contains(needle),
        )
        .toList();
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

  void flash(String msg) {
    toast = msg;
    _toastSurvivesNav = true;
    notifyListeners();
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      toast = '';
      _toastSurvivesNav = false;
      _notify();
    });
  }

  // ---- admin: new distributor ----------------------------------------------
  String ndName = '', ndMobile = '', ndPlace = '', ndGst = '', ndErr = '';

  void setNdName(String v) {
    ndName = v;
    notifyListeners();
  }

  void setNdMobile(String v) {
    ndMobile = v;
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
    if (ndGst.isEmpty) {
      ndErr = 'GST number is required for distributors.';
      _notify();
      return;
    }

    ndErr = '';
    savingOrg = true;
    _notify();

    try {
      final created = await repository.createOrganization(
        type: OrgRole.distributor,
        name: ndName,
        place: ndPlace,
        mobile: ndMobile,
        gst: ndGst,
      );
      if (_disposed) return;
      distributors = await repository.directory(OrgRole.distributor);
      savingOrg = false;
      ndName = ndMobile = ndPlace = ndGst = '';
      flash('${created.name} added · ${created.id}');
      go('aDist');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      savingOrg = false;
      ndErr = e.message;
      _notify();
    }
  }

  bool get ndMobileError => ndErr.isNotEmpty && !isValidMobile(ndMobile);

  // ---- admin: new transfer -------------------------------------------------
  String tTo = 'DST-014', tStart = '', tEnd = '', tErr = '';
  String tFilter = 'all';

  void setTStart(String v) {
    tStart = v;
    notifyListeners();
  }

  void setTEnd(String v) {
    tEnd = v;
    notifyListeners();
  }

  void setTTo(String id) {
    tTo = id;
    notifyListeners();
  }

  void setTFilter(String f) {
    tFilter = f;
    notifyListeners();
  }

  String get tCount {
    if (tStart.length == 8 && tEnd.length == 8) {
      final s = int.tryParse(tStart), e = int.tryParse(tEnd);
      if (s != null && e != null && e >= s) return (e - s + 1).toString();
    }
    return '—';
  }

  List<TransferRecord> get transfersFiltered => tFilter == 'all'
      ? transfers
      : transfers.where((t) => t.status.wire == tFilter).toList();

  bool creatingTransfer = false;

  Future<void> createTransfer() async {
    if (!isValidSerial(tStart) || !isValidSerial(tEnd)) {
      tErr = 'Serials are 8 digits, e.g. 06260001.';
      _notify();
      return;
    }
    if (int.parse(tEnd) < int.parse(tStart)) {
      tErr = 'End serial is lower than the start serial. Swap them around.';
      _notify();
      return;
    }

    tErr = '';
    creatingTransfer = true;
    _notify();

    try {
      // Whether the whole range is actually free to send is the database's
      // call, not the client's — it checks every serial in one statement.
      final created = await repository.createTransfer(
        fromOrgId: orgId,
        toOrgId: tTo,
        serialStart: tStart,
        serialEnd: tEnd,
        markShipped: false,
      );
      if (_disposed) return;
      creatingTransfer = false;
      selectedTransfer = created;
      transfers = await repository.transfersFrom(orgId);
      tStart = tEnd = '';
      go('aTransferDetail');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      creatingTransfer = false;
      tErr = e.message;
      _notify();
    }
  }

  // ---- admin: returns -------------------------------------------------------
  bool resolvingReturn = false;

  /// True once the open escalation has been accepted, which is what shows the
  /// confirmation banner on the detail screen.
  bool get returnResolved => selectedReturn?.isAccepted ?? false;

  void openReturn(ReturnRecord record) {
    selectedReturn = record;
    go('aReturnDetail');
  }

  /// The detail screens render whatever was last selected here, which is how a
  /// tapped list row decides what they show.
  void openTransfer(TransferRecord record) {
    selectedTransfer = record;
    go('aTransferDetail');
  }

  /// Serial ranges held by [selectedOrg], loaded on demand for its detail page.
  List<StockRange> selectedOrgRanges = const [];

  void openOrg(OrgSummary record) {
    selectedOrg = record;
    selectedOrgRanges = const [];
    go('aDistDetail');
    unawaited(_loadOrgRanges(record.id));
  }

  Future<void> _loadOrgRanges(String targetOrgId) async {
    try {
      final snapshot = await repository.stockFor(targetOrgId, serialSample: 0);
      if (_disposed || selectedOrg?.id != targetOrgId) return;
      selectedOrgRanges = snapshot.ranges;
      _notify();
    } on RepositoryException {
      // The detail page still renders without the range breakdown.
    }
  }

  void openSale(SaleRecord record) {
    selectedSale = record;
    go('lSaleDetail');
  }

  Future<void> acceptReturn() => _resolveReturn(accept: true);
  Future<void> rejectReturn() => _resolveReturn(accept: false);

  Future<void> _resolveReturn({required bool accept}) async {
    final target = selectedReturn;
    if (target == null || resolvingReturn) return;

    resolvingReturn = true;
    _notify();

    try {
      final updated = await repository.resolveReturn(target.id, accept: accept);
      if (_disposed) return;
      selectedReturn = updated;
      returns = await repository.returnsFor(orgId: orgId, role: orgRole);
      metrics = await repository.metrics(orgId: orgId, role: orgRole);
      resolvingReturn = false;
      flash(
        accept
            ? '${updated.id} accepted · credit note issued'
            : '${updated.id} rejected — dealer notified.',
      );
    } on RepositoryException catch (e) {
      if (_disposed) return;
      resolvingReturn = false;
      flash(e.message);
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
  bool get lookupFound => orgRole == OrgRole.dealer
      ? (trace?.isSold ?? false) && trace!.soldBy(orgId)
      : trace?.exists ?? false;

  bool get lookupMissing => trace != null && !lookupFound;

  // ---- distributor: new dealer ----------------------------------------------
  String ddName = '', ddMobile = '', ddPlace = '', ddGst = '', ddErr = '';

  void setDdName(String v) {
    ddName = v;
    notifyListeners();
  }

  void setDdMobile(String v) {
    ddMobile = v;
    notifyListeners();
  }

  void setDdPlace(String v) {
    ddPlace = v;
    notifyListeners();
  }

  void setDdGst(String v) {
    ddGst = v;
    notifyListeners();
  }

  Future<void> saveDealer() async {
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

    ddErr = '';
    savingOrg = true;
    _notify();

    try {
      final created = await repository.createOrganization(
        type: OrgRole.dealer,
        name: ddName,
        place: ddPlace,
        mobile: ddMobile,
        gst: ddGst.isEmpty ? null : ddGst,
      );
      if (_disposed) return;
      dealers = await repository.directory(OrgRole.dealer);
      savingOrg = false;
      ddName = ddMobile = ddPlace = ddGst = '';
      flash('${created.name} added · ${created.id}');
      go('dDealers');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      savingOrg = false;
      ddErr = e.message;
      _notify();
    }
  }

  // ---- distributor: send stock to dealer -------------------------------------
  String dtTo = 'DLR-108', dtStart = '', dtEnd = '', dtErr = '';

  void setDtStart(String v) {
    dtStart = v;
    notifyListeners();
  }

  void setDtEnd(String v) {
    dtEnd = v;
    notifyListeners();
  }

  void setDtTo(String id) {
    dtTo = id;
    notifyListeners();
  }

  String get dtCount {
    if (dtStart.length == 8 && dtEnd.length == 8) {
      final s = int.tryParse(dtStart), e = int.tryParse(dtEnd);
      if (s != null && e != null && e >= s) return (e - s + 1).toString();
    }
    return '—';
  }

  Future<void> createDealerTransfer() async {
    if (!isValidSerial(dtStart) || !isValidSerial(dtEnd)) {
      dtErr = 'Serials are 8 digits, e.g. 06260001.';
      _notify();
      return;
    }
    if (int.parse(dtEnd) < int.parse(dtStart)) {
      dtErr = 'End serial is lower than the start serial.';
      _notify();
      return;
    }

    dtErr = '';
    creatingTransfer = true;
    _notify();

    try {
      await repository.createTransfer(
        fromOrgId: orgId,
        toOrgId: dtTo,
        serialStart: dtStart,
        serialEnd: dtEnd,
      );
      if (_disposed) return;
      creatingTransfer = false;
      final dealerName = dealers
          .where((d) => d.id == dtTo)
          .map((d) => d.name)
          .firstOrNull;
      dtStart = dtEnd = '';
      await refreshStock();
      transfers = await repository.transfersFrom(orgId);
      flash(
        'Sent to ${dealerName ?? dtTo} · awaiting their confirmation',
      );
      go('dStock');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      creatingTransfer = false;
      dtErr = e.message;
      _notify();
    }
  }

  // ---- distributor: incoming -------------------------------------------------
  /// Transfer ids currently being confirmed, so each card can show its own
  /// pending state.
  final Set<String> confirming = {};

  bool isConfirmed(String id) =>
      incoming.any((t) => t.id == id && t.isDelivered);

  Future<void> confirmDelivery(String id) async {
    if (confirming.contains(id)) return;
    confirming.add(id);
    _notify();

    try {
      final updated = await repository.confirmTransfer(id, orgId: orgId);
      if (_disposed) return;
      // Ownership of the whole range has moved, so stock and metrics change.
      incoming = await repository.incomingFor(orgId);
      await refreshStock();
      metrics = await repository.metrics(orgId: orgId, role: orgRole);
      confirming.remove(id);
      flash('${updated.id} delivered · ${updated.qty} units added to your stock');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      confirming.remove(id);
      flash(e.message);
    }
  }

  // ---- dealer: sell flow ------------------------------------------------------
  String sSerial = '',
      sName = '',
      sMobile = '',
      sInvoice = '',
      sInvoiceMeta = '',
      sErr = '',
      sInvErr = '';
  int sWarranty = 12;
  bool saving = false;

  /// Result of the last completed ownership check, or null when the field is
  /// incomplete or a check is still running.
  SerialCheck? serialCheck;
  bool checkingSerial = false;

  /// Guards against an earlier, slower check overwriting a later one when the
  /// user keeps typing.
  int _serialCheckSeq = 0;

  void setSSerial(String v) {
    sSerial = v;
    serialCheck = null;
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
      sErr = e.message;
    } finally {
      if (!_disposed && seq == _serialCheckSeq) {
        checkingSerial = false;
        _notify();
      }
    }
  }

  void setSName(String v) {
    sName = v;
    notifyListeners();
  }

  void setSMobile(String v) {
    sMobile = v;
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

  String get sSerialShown => sSerial.isNotEmpty ? sSerial : '06260101';
  String get sNameShown => sName.isNotEmpty ? sName : 'Ramesh Patil';
  String get sMobileShown => sMobile.isNotEmpty ? sMobile : '98604 22317';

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

  void attachPhoto() {
    sInvoice = 'invoice-${sSerial.isNotEmpty ? sSerial : "06260101"}.jpg';
    sInvoiceMeta = 'Photo · 1.8 MB · just now';
    sInvErr = '';
    notifyListeners();
  }

  void attachPdf() {
    sInvoice = 'tax-invoice-4412.pdf';
    sInvoiceMeta = 'PDF · 240 KB · just now';
    sInvErr = '';
    notifyListeners();
  }

  void clearInvoice() {
    sInvoice = '';
    sInvoiceMeta = '';
    notifyListeners();
  }

  /// The sale that was just written — backs the confirmation screen.
  SaleRecord? lastSale;

  Future<void> completeSale() async {
    if (sInvoice.isEmpty) {
      sInvErr =
          'An invoice photo or PDF is required before the sale can be saved.';
      _notify();
      return;
    }
    sInvErr = '';
    saving = true;
    _notify();

    try {
      lastSale = await repository.recordSale(
        serial: sSerial,
        orgId: orgId,
        farmerName: sName,
        farmerMobile: sMobile,
        warrantyMonths: sWarranty,
        invoicePath: sInvoice,
        invoiceMeta: sInvoiceMeta,
      );
      if (_disposed) return;
      saving = false;
      // The serial has left stock — refresh so the stock screen and the
      // pick-from-stock chips no longer offer it.
      unawaited(refreshStock());
      go('lSellDone');
    } on RepositoryException catch (e) {
      if (_disposed) return;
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

  /// Resets the sell flow so the next sale starts clean.
  void startNewSale() {
    sSerial = '';
    sName = '';
    sMobile = '';
    sInvoice = '';
    sInvoiceMeta = '';
    sErr = '';
    sInvErr = '';
    sWarranty = 12;
    serialCheck = null;
    lastSale = null;
    go('lSell1');
  }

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
      rTrace = SerialTrace.notFound(serial);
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

  void pickReplacement(String s) {
    rNew = s;
    rErr = '';
    notifyListeners();
  }

  /// Replaceable only when this dealer sold it and the cover is still live.
  bool get rFound =>
      (rTrace?.isSold ?? false) && rTrace!.soldBy(orgId) && rTrace!.warrantyActive;

  bool get rMissing => rTrace != null && !rFound;

  String get rSerialShown => rSerial.isNotEmpty ? rSerial : '—';
  String get rNewShown =>
      rNew.isNotEmpty ? rNew : (replacementOptions.firstOrNull?.serial ?? '—');

  /// The date the swapped-in unit inherits — no new warranty period starts.
  String get rWarrantyEndShown => rTrace?.sale?.warrantyEndLabel ?? '—';

  /// Enters the replace flow with the serial already filled in, from a sale
  /// row or a warranty check.
  void startReplace(String serial) {
    rNew = '';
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
      rErr = 'Pick a replacement serial from your stock.';
      _notify();
      return;
    }
    if (replacing) return;

    rErr = '';
    replacing = true;
    _notify();

    try {
      await repository.replaceUnit(
        orgId: orgId,
        damagedSerial: rSerial,
        replacementSerial: rNew,
      );
      if (_disposed) return;
      replacing = false;
      // The swapped-out unit is now held as damaged and the replacement has
      // left stock, so both lists change.
      await refreshStock();
      damagedHeld = await repository.damagedHeldBy(orgId);
      replacementOptions = await repository.replacementOptions(orgId);
      mySales = await repository.salesFor(orgId);
      go('lRepDone');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      replacing = false;
      rErr = e.message;
      _notify();
    }
  }

  // ---- dealer: escalate ---------------------------------------------------------
  String eSerial = '', eReason = '', eErr = '', eEvidencePath = '';
  bool eEvidence = false;
  bool escalating = false;

  void setEReason(String v) {
    eReason = v;
    notifyListeners();
  }

  void pickDamagedHeld(String s) {
    eSerial = s;
    eErr = '';
    notifyListeners();
  }

  void attachEvidence() {
    eEvidence = true;
    eEvidencePath = 'damage-${eSerial.isEmpty ? "unit" : eSerial}.jpg';
    eErr = '';
    notifyListeners();
  }

  Future<void> submitEscalation() async {
    if (eSerial.isEmpty) {
      eErr = 'Pick the damaged unit you are escalating.';
      _notify();
      return;
    }
    if (eReason.trim().isEmpty) {
      eErr = 'Describe the fault so Admin can assess the claim.';
      _notify();
      return;
    }
    if (!eEvidence) {
      eErr = 'A photo of the damaged unit is required for escalation.';
      _notify();
      return;
    }
    if (escalating) return;

    eErr = '';
    escalating = true;
    _notify();

    try {
      final created = await repository.raiseReturn(
        orgId: orgId,
        serial: eSerial,
        reason: eReason,
        evidencePath: eEvidencePath,
      );
      if (_disposed) return;
      escalating = false;
      eReason = '';
      eEvidence = false;
      eEvidencePath = '';
      damagedHeld = await repository.damagedHeldBy(orgId);
      returns = await repository.returnsFor(orgId: orgId, role: orgRole);
      flash('Escalated to Admin · ${created.id} created');
    } on RepositoryException catch (e) {
      if (_disposed) return;
      escalating = false;
      eErr = e.message;
      _notify();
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

  List<StockRange> get stockRanges =>
      stockEmpty ? const [] : (stock?.ranges ?? const []);

  /// The subset of serials offered as pick-from-stock chips.
  List<String> get stockSerials =>
      stockEmpty ? const [] : (stock?.serials ?? const []);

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
  List<TransferRecord> incoming = const [];
  List<ReturnRecord> returns = const [];
  List<SaleRecord> mySales = const [];
  List<SaleRecord> networkSales = const [];
  List<OrgSummary> distributors = const [];
  List<OrgSummary> dealers = const [];
  List<NotificationRecord> notifications = const [];

  /// Drives the bell badge. It used to be hardcoded `true` on two dashboards
  /// and absent on the third, so it carried no information at all.
  int get unreadNotifications =>
      notifications.where((n) => n.isUnread).length;

  bool get hasUnreadNotifications => unreadNotifications > 0;
  List<HeldUnit> damagedHeld = const [];
  List<HeldUnit> replacementOptions = const [];
  List<MonthlySales> salesChart = const [];

  /// Export rows on the reports screen, sized from the real record counts.
  List<({String name, String rows})> get exportRows => [
    (
      name: 'Sales register',
      rows: '${thousands(networkSales.length)} rows · last 100',
    ),
    (name: 'Stock movement', rows: '${transfers.length} transfers'),
    (name: 'Warranty claims', rows: '${returns.length} rows'),
    (
      name: 'Distributor & dealer master',
      rows: '${distributors.length} + ${dealers.length} rows',
    ),
  ];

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

  /// Loads everything the current session can see, in parallel. Called once on
  /// construction and again after sign-in; [go] then refreshes the narrower
  /// slice each screen needs.
  Future<void> bootstrap() async {
    final seq = ++_loadSeq;
    final scopedOrg = orgId;
    final scopedRole = orgRole;

    loading = true;
    loadError = '';
    _notify();

    try {
      final results = await Future.wait([
        repository.metrics(orgId: scopedOrg, role: scopedRole),
        repository.stockFor(scopedOrg),
        repository.transfersFrom(scopedOrg),
        repository.incomingFor(scopedOrg),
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
      ]);

      if (_disposed || seq != _loadSeq) return;

      metrics = results[0] as DashboardMetrics;
      stock = results[1] as StockSnapshot;
      transfers = results[2] as List<TransferRecord>;
      incoming = results[3] as List<TransferRecord>;
      returns = results[4] as List<ReturnRecord>;
      mySales = results[5] as List<SaleRecord>;
      networkSales = results[6] as List<SaleRecord>;
      notifications = results[7] as List<NotificationRecord>;
      distributors = results[8] as List<OrgSummary>;
      dealers = results[9] as List<OrgSummary>;
      damagedHeld = results[10] as List<HeldUnit>;
      replacementOptions = results[11] as List<HeldUnit>;
      myOrg = results[12] as Organization?;
      salesChart = results[13] as List<MonthlySales>;

      _applyDefaultSelections();
    } on RepositoryException catch (e) {
      if (_disposed || seq != _loadSeq) return;
      loadError = e.message;
    } finally {
      if (!_disposed && seq == _loadSeq) {
        loading = false;
        _notify();
      }
    }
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

    selectedTransfer ??= transfers.isNotEmpty
        ? transfers.first
        : (incoming.isNotEmpty ? incoming.first : null);
    selectedReturn ??= returns.isNotEmpty ? returns.first : null;
    selectedOrg ??= distributors.isNotEmpty ? distributors.first : null;
    selectedSale ??= networkSales.isNotEmpty
        ? networkSales.first
        : (mySales.isNotEmpty ? mySales.first : null);

    _applyDefaultPickers();
  }

  void _applyDefaultPickers() {
    if (eSerial.isEmpty && damagedHeld.isNotEmpty) {
      eSerial = damagedHeld.first.serial;
    }
    if (tTo.isEmpty && distributors.isNotEmpty) tTo = distributors.first.id;
    if (dtTo.isEmpty && dealers.isNotEmpty) dtTo = dealers.first.id;
  }

  /// Refreshes just the data the screen being opened depends on, so lists are
  /// current without re-running the whole bootstrap on every navigation.
  Future<void> _refreshFor(String screen) async {
    final scopedOrg = orgId;
    final scopedRole = orgRole;

    Future<void> run(Future<void> Function() body) async {
      try {
        await body();
        if (!_disposed) _notify();
      } on RepositoryException catch (e) {
        if (_disposed) return;
        loadError = e.message;
        _notify();
      }
    }

    switch (screen) {
      case 'aDash' || 'dDash' || 'lDash':
        await run(() async {
          metrics = await repository.metrics(orgId: scopedOrg, role: scopedRole);
        });
      case 'aTransfers':
        await run(() async {
          transfers = await repository.transfersFrom(scopedOrg);
        });
      case 'dIncoming':
        await run(() async {
          incoming = await repository.incomingFor(scopedOrg);
        });
      case 'aReturns':
        await run(() async {
          returns = await repository.returnsFor(orgId: scopedOrg, role: scopedRole);
        });
      case 'aDist':
        await run(() async {
          distributors = await repository.directory(OrgRole.distributor);
        });
      case 'dDealers' || 'dTransferNew':
        await run(() async {
          dealers = await repository.directory(OrgRole.dealer);
        });
      case 'aSales' || 'dSales':
        await run(() async {
          networkSales = await repository.networkSales(
            orgId: scopedOrg,
            role: scopedRole,
          );
        });
      case 'lSales':
        await run(() async {
          mySales = await repository.salesFor(scopedOrg);
        });
      case 'lStock' || 'dStock' || 'lSell1':
        await refreshStock();
      case 'lRep2':
        await run(() async {
          replacementOptions = await repository.replacementOptions(scopedOrg);
        });
      case 'lReturnNew':
        await run(() async {
          damagedHeld = await repository.damagedHeldBy(scopedOrg);
        });
      case 'aReports':
        await run(() async {
          salesChart = await repository.salesByMonth(
            orgId: scopedOrg,
            role: scopedRole,
          );
        });
      case 'aNotif' || 'dNotif' || 'lNotif':
        await run(() async {
          notifications = await repository.notificationsFor(
            orgId: scopedOrg,
            role: scopedRole,
          );
          _notify();
          // Opening the list is what marks it read — that is the only signal
          // this app has, since there is no per-row tap target.
          if (notifications.any((n) => n.isUnread)) {
            notifications = await repository.markNotificationsRead(
              orgId: scopedOrg,
              role: scopedRole,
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
    },
    'newDist': {'name': ndName, 'mobile': ndMobile, 'place': ndPlace, 'gst': ndGst},
    'newDealer': {'name': ddName, 'mobile': ddMobile, 'place': ddPlace, 'gst': ddGst},
    'transferNew': {'to': tTo, 'start': tStart, 'end': tEnd},
    'dealerTransfer': {'to': dtTo, 'start': dtStart, 'end': dtEnd},
    'escalate': {
      'serial': eSerial,
      'reason': eReason,
      'evidence': eEvidence,
      'evidencePath': eEvidencePath,
    },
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

    final nd = sub('newDist');
    ndName = str(nd, 'name');
    ndMobile = str(nd, 'mobile');
    ndPlace = str(nd, 'place');
    ndGst = str(nd, 'gst');

    final dd = sub('newDealer');
    ddName = str(dd, 'name');
    ddMobile = str(dd, 'mobile');
    ddPlace = str(dd, 'place');
    ddGst = str(dd, 'gst');

    final tn = sub('transferNew');
    tTo = str(tn, 'to');
    tStart = str(tn, 'start');
    tEnd = str(tn, 'end');

    final dt = sub('dealerTransfer');
    dtTo = str(dt, 'to');
    dtStart = str(dt, 'start');
    dtEnd = str(dt, 'end');

    final esc = sub('escalate');
    eSerial = str(esc, 'serial');
    eReason = str(esc, 'reason');
    eEvidence = esc['evidence'] as bool? ?? false;
    eEvidencePath = str(esc, 'evidencePath');

    final rep = sub('replace');
    rSerial = str(rep, 'serial');
    rReason = str(rep, 'reason');
    rNew = str(rep, 'new');

    lookup = data['lookup'] as String? ?? '';

    final restoredScreen = data['screen'] as String? ?? homeScreen;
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

    selectedTransfer = byId(
      want['transfer'],
      [...transfers, ...incoming],
      (t) => t.id,
    );
    selectedReturn = byId(want['return'], returns, (r) => r.id);
    selectedOrg = byId(
      want['org'],
      [...distributors, ...dealers],
      (o) => o.org.id,
    );
    selectedSale = byId(
      want['sale'],
      [...networkSales, ...mySales],
      (s) => s.id,
    );

    _applyDefaultPickers();

    // The row the user had open is gone (resolved, deleted, or no longer
    // visible to them). Send them back to the list rather than render a
    // different record in its place.
    const detailFor = {
      'aTransferDetail': ('transfer', 'aTransfers'),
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
    _toastTimer?.cancel();
    super.dispose();
  }
}
