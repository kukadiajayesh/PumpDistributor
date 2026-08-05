import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/mock_data.dart';

/// Single flat app state + business logic, ported 1:1 from the prototype's
/// `class Component extends DCLogic { state = {...} ... }`. One instance is
/// created in `main.dart` and the whole screen tree listens to it — this
/// mirrors the prototype's own single-state-object, re-render-on-any-change
/// model instead of introducing per-feature state slices.
class AppState extends ChangeNotifier {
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

  void doLogin() {
    if (email.isEmpty || pw.isEmpty) {
      authErr = 'Enter both your email and password to continue.';
      notifyListeners();
      return;
    }
    if (pw != 'pump1234') {
      authErr =
          'That email and password don’t match. Check your password or reset it below.';
      notifyListeners();
      return;
    }
    busy = true;
    authErr = '';
    notifyListeners();
    Timer(const Duration(milliseconds: 1100), () {
      final home = email.startsWith('admin')
          ? 'aDash'
          : email.startsWith('dist')
          ? 'dDash'
          : 'lDash';
      busy = false;
      if (bioOn) bioEmail = email;
      go(home);
    });
  }

  void toggleBio() {
    bioOn = !bioOn;
    bioEmail = bioOn ? (email.isNotEmpty ? email : 'dealer@saipump.in') : '';
    notifyListeners();
  }

  void bioLogin() {
    if (bioBusy) return;
    bioBusy = true;
    authErr = '';
    notifyListeners();
    Timer(const Duration(milliseconds: 900), () {
      final e = bioEmail.isNotEmpty ? bioEmail : 'dealer@saipump.in';
      final home = e.startsWith('admin')
          ? 'aDash'
          : e.startsWith('dist')
          ? 'dDash'
          : 'lDash';
      bioBusy = false;
      go(home);
    });
  }

  /// Clears the session and returns to sign-in (prototype's `signOut`).
  void signOut() {
    email = '';
    pw = '';
    authErr = '';
    go('login');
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

  void setSSerial(String v) {
    sSerial = v;
    notifyListeners();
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

  void pickStockSerial(String s) {
    sSerial = s;
    notifyListeners();
  }

  int get _sn => int.tryParse(sSerial) ?? -1;
  bool get sLen => sSerial.length == 8;
  bool get sIn => sLen && _sn >= 6260101 && _sn <= 6260146;
  bool get sBad => sLen && !sIn;
  String get sMsg => _sn == 6260014
      ? 'Already sold on Jul 12, 2026 to Ramesh Patil. Use warranty check instead.'
      : 'This serial is not in your stock. Check the nameplate, or ask Krishna Agri to transfer it.';
  String get sSerialShown => sSerial.isNotEmpty ? sSerial : '06260101';
  String get sNameShown => sName.isNotEmpty ? sName : 'Ramesh Patil';
  String get sMobileShown => sMobile.isNotEmpty ? sMobile : '98604 22317';
  String get sEnd => kWarrantyEnd[sWarranty] ?? '';

  /// Mirrors `sNameBorder` / `sMobileBorder`: each field turns red only when a
  /// submit failed *and* that specific field is the invalid one.
  bool get sNameError => sErr.isNotEmpty && sName.trim().isEmpty;
  bool get sMobileError => sErr.isNotEmpty && !_mobileRe.hasMatch(sMobile);

  void toSell2() {
    if (sSerial.length != 8) {
      sErr = '';
      notifyListeners();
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

  void completeSale() {
    if (sInvoice.isEmpty) {
      sInvErr =
          'An invoice photo or PDF is required before the sale can be saved.';
      notifyListeners();
      return;
    }
    sInvErr = '';
    saving = true;
    notifyListeners();
    Timer(const Duration(milliseconds: 900), () {
      saving = false;
      go('lSellDone');
    });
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

  // ---- dealer: stock ---------------------------------------------------------------
  bool stockEmpty = false;
  void toggleStockEmpty() {
    stockEmpty = !stockEmpty;
    notifyListeners();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }
}
