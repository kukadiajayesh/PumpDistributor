import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/mock_data.dart';
import '../models/app_user.dart';
import '../models/pump.dart';
import '../models/sale_record.dart';
import '../models/stock.dart';
import '../repositories/in_memory_pump_repository.dart';
import '../repositories/pump_repository.dart';
import '../services/auth_service.dart';
import '../util/dates.dart';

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
    // Warm the dealer stock straight away. Against the in-memory repository
    // this resolves in a microtask, so screens have real data by the first
    // frame; against Supabase the screens render their loading state first.
    unawaited(refreshStock());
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

  void go(String next) {
    history.add(screen);
    if (history.length > 12) history.removeAt(0);
    screen = next;
    role = sectionRole(next) ?? role;
    toast = '';
    notifyListeners();
  }

  void back() {
    screen = history.isNotEmpty ? history.removeLast() : 'aDash';
    notifyListeners();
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
    unawaited(refreshStock());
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
    stock = null;
    serialCheck = null;
    loadingStock = false;
    go('login');
    await auth.signOut();
  }

  /// Account record for the role currently being viewed.
  Profile get profile => kProfiles[role] ?? kProfiles['dealer']!;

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
    if (v.isEmpty || !v.contains('@')) {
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

  void flash(String msg) {
    toast = msg;
    notifyListeners();
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      toast = '';
      notifyListeners();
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

  static final _mobileRe = RegExp(r'^[0-9 ]{10,12}$');

  void saveDist() {
    if (ndName.isEmpty || ndPlace.isEmpty) {
      ndErr = 'Business name and place are required.';
      notifyListeners();
      return;
    }
    if (!_mobileRe.hasMatch(ndMobile)) {
      ndErr =
          'Enter a valid 10-digit mobile number — it becomes their login contact.';
      notifyListeners();
      return;
    }
    if (ndGst.isEmpty) {
      ndErr = 'GST number is required for distributors.';
      notifyListeners();
      return;
    }
    ndErr = '';
    go('aDist');
  }

  bool get ndMobileError => ndErr.isNotEmpty && !_mobileRe.hasMatch(ndMobile);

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

  List<Transfer> get transfersFiltered => tFilter == 'all'
      ? kTransfers
      : kTransfers.where((t) => t.status == tFilter).toList();

  void createTransfer() {
    if (tStart.length != 8 || tEnd.length != 8) {
      tErr = 'Serials are 8 digits, e.g. 06260001.';
      notifyListeners();
      return;
    }
    final s = int.parse(tStart), e = int.parse(tEnd);
    if (e < s) {
      tErr = 'End serial is lower than the start serial. Swap them around.';
      notifyListeners();
      return;
    }
    if (s < 6260101) {
      tErr =
          'Serials 06260001–06260100 are already transferred to Krishna Agri (TRF-2261).';
      notifyListeners();
      return;
    }
    tErr = '';
    go('aTransferDetail');
  }

  // ---- admin: returns -------------------------------------------------------
  bool returnResolved = false;
  void acceptReturn() {
    returnResolved = true;
    notifyListeners();
  }

  void rejectReturn() => flash('Return rejected — dealer notified.');

  // ---- admin: lookup ----------------------------------------------------------
  String lookup = '';
  String? lookupRes;

  void setLookup(String v) {
    lookup = v;
    notifyListeners();
  }

  void doLookup() {
    final v = lookup.trim();
    lookupRes = v == '06260014' ? 'found' : 'missing';
    notifyListeners();
  }

  bool get lookupFound => lookupRes == 'found';
  bool get lookupMissing => lookupRes == 'missing';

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

  void saveDealer() {
    if (ddName.isEmpty || ddPlace.isEmpty) {
      ddErr = 'Shop name and place are required.';
      notifyListeners();
      return;
    }
    if (!_mobileRe.hasMatch(ddMobile)) {
      ddErr = 'Enter a valid 10-digit mobile number.';
      notifyListeners();
      return;
    }
    ddErr = '';
    go('dDealers');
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

  void createDealerTransfer() {
    if (dtStart.length != 8 || dtEnd.length != 8) {
      dtErr = 'Serials are 8 digits, e.g. 06260001.';
      notifyListeners();
      return;
    }
    final s = int.parse(dtStart), e = int.parse(dtEnd);
    if (e < s) {
      dtErr = 'End serial is lower than the start serial.';
      notifyListeners();
      return;
    }
    if (e > 6260340) {
      dtErr =
          'You only hold 06260001–06260340. Confirm the incoming transfer first to widen your range.';
      notifyListeners();
      return;
    }
    dtErr = '';
    flash('Sent to Sai Pump Center · awaiting their confirmation');
    go('dStock');
  }

  // ---- distributor: incoming -------------------------------------------------
  final Map<String, bool> confirmed = {};

  void confirmDelivery(String id) {
    confirmed[id] = true;
    flash('$id delivered · stock updated');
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
  bool get sMobileError => sErr.isNotEmpty && !_mobileRe.hasMatch(sMobile);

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
    if (!_mobileRe.hasMatch(sMobile)) {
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

  void setRSerial(String v) {
    rSerial = v;
    notifyListeners();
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

  bool get rFound => rSerial == '06251884';
  bool get rMissing => rSerial.length == 8 && rSerial != '06251884';
  String get rSerialShown => rSerial.isNotEmpty ? rSerial : '06251884';
  String get rNewShown => rNew.isNotEmpty ? rNew : '06260031';

  void toRep2() {
    if (rSerial != '06251884') return;
    go('lRep2');
  }

  void doReplace() {
    if (rNew.isEmpty) {
      rErr = 'Pick a replacement serial from your stock.';
      notifyListeners();
      return;
    }
    rErr = '';
    go('lRepDone');
  }

  // ---- dealer: escalate ---------------------------------------------------------
  String eSerial = '06251884', eReason = '', eErr = '';
  bool eEvidence = false;

  void setEReason(String v) {
    eReason = v;
    notifyListeners();
  }

  void pickDamagedHeld(String s) {
    eSerial = s;
    notifyListeners();
  }

  void attachEvidence() {
    eEvidence = true;
    eErr = '';
    notifyListeners();
  }

  void submitEscalation() {
    if (eReason.trim().isEmpty) {
      eErr = 'Describe the fault so Admin can assess the claim.';
      notifyListeners();
      return;
    }
    if (!eEvidence) {
      eErr = 'A photo of the damaged unit is required for escalation.';
      notifyListeners();
      return;
    }
    eErr = '';
    flash('Escalated to Admin · RTN-0043 created');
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

  @override
  void dispose() {
    _disposed = true;
    _toastTimer?.cancel();
    super.dispose();
  }
}
