import '../models/metrics.dart';
import '../models/notification_record.dart';
import '../models/organization.dart';
import '../models/pump.dart';
import '../models/return_record.dart';
import '../models/sale_record.dart';
import '../models/stock.dart';
import '../models/trace.dart';
import '../models/transfer.dart';
import '../util/dates.dart';
import 'pump_repository.dart';

/// Organization ids from the seed, so callers can refer to them without
/// hard-coding strings.
abstract final class DemoOrgs {
  static const admin = 'ADM-001';
  static const distributor = 'DST-014';
  static const dealer = 'DLR-108';
  static const dealerJaiKisan = 'DLR-102';
  static const dealerAnnapurna = 'DLR-096';
  static const dealerEmpty = 'DLR-091';
}

class _Row {
  _Row({required this.serial, required this.ownerOrgId, required this.status});

  final String serial;
  String ownerOrgId;
  PumpStatus status;
  String? transferId;
  DateTime? receivedOn;
  String? replacedBy;
  DateTime? replacedOn;
  String modelLabel = 'V4 · 1.5 HP · 12 stage';
}

class _Notification {
  _Notification(this.record, {this.orgId, this.audience});
  NotificationRecord record;
  final String? orgId;
  final OrgRole? audience;
}

/// In-memory stand-in for the Postgres schema, seeded to match
/// `supabase/seed.sql` — same organizations, serial ranges, transfers, sales,
/// escalations and on-hand counts (46 / 28 / 12 / 0).
///
/// This is the default repository, which is what lets the app run and the
/// widget tests pass with no Supabase project configured. It enforces the same
/// invariants the database does — a serial cannot be sold twice, a dealer
/// cannot transfer stock it does not hold, only admin resolves escalations —
/// so the demo behaves like the real thing rather than merely looking like it.
class InMemoryPumpRepository implements PumpRepository {
  InMemoryPumpRepository({DateTime? now}) : _now = now ?? DateTime.now() {
    _seed();
  }

  final DateTime _now;

  final Map<String, _Row> _rows = {};
  final Map<String, Organization> _orgs = {};
  final Map<String, SaleRecord> _salesBySerial = {};
  final Map<String, TransferRecord> _transfers = {};
  final Map<String, ReturnRecord> _returns = {};
  final List<_Notification> _notifications = [];

  int _saleSeq = 0;
  int _transferSeq = 2267;
  int _dealerTransferSeq = 884;
  int _returnSeq = 43;
  int _distributorSeq = 15;
  int _dealerSeq = 109;

  // ================================================================= seed ===

  static const _firstSerial = 6259451;
  static const _lastSerial = 6260540;

  static String _fmt(int n) => n.toString().padLeft(8, '0');

  void _seed() {
    _seedOrgs();

    for (var n = _firstSerial; n <= _lastSerial; n++) {
      final serial = _fmt(n);
      _rows[serial] = _Row(
        serial: serial,
        ownerOrgId: DemoOrgs.admin,
        status: PumpStatus.inStock,
      );
    }
    // Every ninth unit is the larger model, matching the seed.
    for (var n = _firstSerial; n <= _lastSerial; n++) {
      if (n % 9 == 0) _rows[_fmt(n)]!.modelLabel = 'V4 · 2 HP · 14 stage';
    }

    _seedTransfers();
    _seedHoldings();
    _seedSales();
    _seedReturns();
    _seedNotifications();
  }

  void _seedOrgs() {
    void add(
      String id,
      OrgRole role,
      String name, {
      String? place,
      String? mobile,
      String? email,
      String? gst,
      String? initials,
      String? parent,
      bool hasPassword = false,
    }) {
      _orgs[id] = Organization(
        id: id,
        role: role,
        name: name,
        place: place,
        mobile: mobile,
        email: email,
        gst: gst,
        initials: initials,
        parentId: parent,
        hasPassword: hasPassword,
      );
    }

    // The three addresses that match seed.sql's demo auth users come first;
    // the rest are plausible stand-ins so no directory row renders blank. Only
    // those three actually have a password behind them in seed.sql (the demo
    // sign-in accounts), so they are the only ones seeded with hasPassword.
    add(
      DemoOrgs.admin,
      OrgRole.admin,
      'Sai Pumps Manufacturing',
      place: 'Kolhapur, MH',
      mobile: '90000 00001',
      email: 'admin@pumpco.in',
      gst: '27AAAPS0000A1Z1',
      initials: 'SP',
      hasPassword: true,
    );

    add(
      DemoOrgs.distributor,
      OrgRole.distributor,
      'Krishna Agri Distributors',
      place: 'Nashik, MH',
      mobile: '99000 14014',
      email: 'distributor@krishnaagri.in',
      gst: '27AABCK1111B1Z2',
      initials: 'KA',
      parent: DemoOrgs.admin,
      hasPassword: true,
    );
    add(
      'DST-011',
      OrgRole.distributor,
      'Godavari Pumps & Motors',
      place: 'Aurangabad, MH',
      mobile: '99000 11011',
      email: 'office@godavaripumps.in',
      gst: '27AABCG2222C1Z3',
      initials: 'GP',
      parent: DemoOrgs.admin,
    );
    add(
      'DST-009',
      OrgRole.distributor,
      'Sahyadri Irrigation Co.',
      place: 'Satara, MH',
      mobile: '99000 09009',
      email: 'office@sahyadriirrigation.in',
      gst: '27AABCS3333D1Z4',
      initials: 'SI',
      parent: DemoOrgs.admin,
    );
    add(
      'DST-006',
      OrgRole.distributor,
      'Bhima Borewell Supply',
      place: 'Solapur, MH',
      mobile: '99000 06006',
      email: 'office@bhimaborewell.in',
      gst: '27AABCB4444E1Z5',
      initials: 'BB',
      parent: DemoOrgs.admin,
    );

    add(
      DemoOrgs.dealer,
      OrgRole.dealer,
      'Sai Pump Center',
      place: 'Sinnar',
      mobile: '99700 12238',
      email: 'dealer@saipump.in',
      initials: 'SP',
      parent: DemoOrgs.distributor,
      hasPassword: true,
    );
    add(
      DemoOrgs.dealerJaiKisan,
      OrgRole.dealer,
      'Jai Kisan Traders',
      place: 'Niphad',
      mobile: '98815 40092',
      email: 'owner@jaikisantraders.in',
      initials: 'JK',
      parent: DemoOrgs.distributor,
    );
    add(
      DemoOrgs.dealerAnnapurna,
      OrgRole.dealer,
      'Annapurna Agro',
      place: 'Dindori',
      mobile: '97640 71155',
      email: 'owner@annapurnaagro.in',
      initials: 'AA',
      parent: DemoOrgs.distributor,
    );
    add(
      DemoOrgs.dealerEmpty,
      OrgRole.dealer,
      'Balaji Borewell',
      place: 'Yeola',
      mobile: '90280 33471',
      email: 'owner@balajiborewell.in',
      initials: 'BB',
      parent: DemoOrgs.distributor,
    );
  }

  void _seedTransfers() {
    void add(
      String id,
      String from,
      String to,
      String start,
      String end,
      TransferStatus status, {
      required DateTime created,
      DateTime? shipped,
      DateTime? delivered,
    }) {
      _transfers[id] = TransferRecord(
        id: id,
        fromOrgId: from,
        toOrgId: to,
        fromName: _orgs[from]?.name,
        toName: _orgs[to]?.name,
        toPlace: _orgs[to]?.place,
        serialStart: start,
        serialEnd: end,
        qty: int.parse(end) - int.parse(start) + 1,
        status: status,
        createdAt: created,
        shippedAt: shipped,
        deliveredAt: delivered,
      );
    }

    add(
      'TRF-2240',
      DemoOrgs.admin,
      DemoOrgs.distributor,
      '06259851',
      '06259950',
      TransferStatus.delivered,
      created: DateTime(2026, 6, 28),
      shipped: DateTime(2026, 6, 29),
      delivered: DateTime(2026, 7, 1),
    );
    add(
      'TRF-2258',
      DemoOrgs.admin,
      DemoOrgs.distributor,
      '06259451',
      '06259650',
      TransferStatus.delivered,
      created: DateTime(2026, 7, 15),
      shipped: DateTime(2026, 7, 16),
      delivered: DateTime(2026, 7, 18),
    );
    add(
      'TRF-2261',
      DemoOrgs.admin,
      DemoOrgs.distributor,
      '06260001',
      '06260100',
      TransferStatus.delivered,
      created: DateTime(2026, 7, 24),
      shipped: DateTime(2026, 7, 25),
      delivered: DateTime(2026, 7, 26),
    );
    add(
      'TRF-2262',
      DemoOrgs.admin,
      DemoOrgs.distributor,
      '06260101',
      '06260340',
      TransferStatus.delivered,
      created: DateTime(2026, 7, 26),
      shipped: DateTime(2026, 7, 26),
      delivered: DateTime(2026, 7, 27),
    );

    add(
      'TRF-2260',
      DemoOrgs.admin,
      'DST-011',
      '06259801',
      '06259900',
      TransferStatus.shipped,
      created: DateTime(2026, 7, 22),
      shipped: DateTime(2026, 7, 23),
    );
    add(
      'TRF-2264',
      DemoOrgs.admin,
      DemoOrgs.distributor,
      '06260341',
      '06260490',
      TransferStatus.shipped,
      created: DateTime(2026, 7, 29),
      shipped: DateTime(2026, 7, 29),
    );

    add(
      'TRF-2259',
      DemoOrgs.admin,
      'DST-009',
      '06259651',
      '06259800',
      TransferStatus.created,
      created: DateTime(2026, 7, 21),
    );
    add(
      'TRF-2266',
      DemoOrgs.admin,
      DemoOrgs.distributor,
      '06260491',
      '06260540',
      TransferStatus.created,
      created: DateTime(2026, 7, 30),
    );

    add(
      'TRF-D-0883',
      DemoOrgs.distributor,
      DemoOrgs.dealerAnnapurna,
      '06260175',
      '06260186',
      TransferStatus.delivered,
      created: DateTime(2026, 7, 23),
      shipped: DateTime(2026, 7, 23),
      delivered: DateTime(2026, 7, 24),
    );
    add(
      'TRF-D-0882',
      DemoOrgs.distributor,
      DemoOrgs.dealerJaiKisan,
      '06260147',
      '06260174',
      TransferStatus.delivered,
      created: DateTime(2026, 7, 25),
      shipped: DateTime(2026, 7, 25),
      delivered: DateTime(2026, 7, 26),
    );
    add(
      'TRF-D-0881',
      DemoOrgs.distributor,
      DemoOrgs.dealer,
      '06260101',
      '06260146',
      TransferStatus.delivered,
      created: DateTime(2026, 7, 27),
      shipped: DateTime(2026, 7, 27),
      delivered: DateTime(2026, 7, 28),
    );
  }

  void _seedHoldings() {
    void assign(
      int from,
      int to,
      String org,
      String transferId,
      DateTime received,
    ) {
      for (var n = from; n <= to; n++) {
        final row = _rows[_fmt(n)];
        if (row == null) continue;
        row.ownerOrgId = org;
        row.transferId = transferId;
        row.receivedOn = received;
      }
    }

    assign(
      6259451,
      6259650,
      DemoOrgs.distributor,
      'TRF-2258',
      DateTime(2026, 7, 18),
    );
    assign(
      6259851,
      6259950,
      DemoOrgs.distributor,
      'TRF-2240',
      DateTime(2026, 7, 1),
    );
    assign(
      6260001,
      6260100,
      DemoOrgs.distributor,
      'TRF-2261',
      DateTime(2026, 7, 26),
    );
    assign(
      6260101,
      6260340,
      DemoOrgs.distributor,
      'TRF-2262',
      DateTime(2026, 7, 27),
    );

    assign(
      6260101,
      6260146,
      DemoOrgs.dealer,
      'TRF-D-0881',
      DateTime(2026, 7, 28),
    );
    assign(
      6260147,
      6260174,
      DemoOrgs.dealerJaiKisan,
      'TRF-D-0882',
      DateTime(2026, 7, 26),
    );
    assign(
      6260175,
      6260186,
      DemoOrgs.dealerAnnapurna,
      'TRF-D-0883',
      DateTime(2026, 7, 24),
    );

    // Units swapped out under warranty and still held by the dealer.
    void replaced(String serial, String org, String by, int daysAgo) {
      final row = _rows[serial];
      if (row == null) return;
      row.ownerOrgId = org;
      row.status = PumpStatus.replaced;
      row.replacedBy = by;
      row.replacedOn = _now.subtract(Duration(days: daysAgo));
    }

    replaced('06259901', DemoOrgs.dealer, '06260101', 9);
    replaced('06259902', DemoOrgs.dealer, '06260102', 7);
    replaced('06259903', DemoOrgs.dealer, '06260103', 4);
    replaced('06259871', DemoOrgs.dealerJaiKisan, '06260147', 5);
    replaced('06259911', DemoOrgs.dealerAnnapurna, '06260175', 3);
  }

  void _seedSales() {
    // Fixed dates, matching what the designs show.
    _seedSale(
      '06260014',
      DemoOrgs.dealer,
      'Ramesh Patil',
      '98604 22317',
      DateTime(2026, 7, 12),
      12,
    );
    _seedSale(
      '06260011',
      DemoOrgs.dealer,
      'Sunita Jadhav',
      '97655 10298',
      DateTime(2026, 7, 10),
      6,
    );
    _seedSale(
      '06260008',
      DemoOrgs.dealerJaiKisan,
      'Vikas Shinde',
      '99224 77410',
      DateTime(2026, 7, 8),
      12,
    );
    _seedSale(
      '06259912',
      DemoOrgs.dealerAnnapurna,
      'Anil Deshmukh',
      '90495 66123',
      DateTime(2026, 7, 3),
      3,
    );
    _seedSale(
      '06259904',
      DemoOrgs.dealer,
      'Mangal Kale',
      '98811 30945',
      DateTime(2026, 6, 28),
      12,
    );
    _seedSale(
      '06259877',
      DemoOrgs.dealerJaiKisan,
      'Dattatray More',
      '97300 55218',
      DateTime(2026, 6, 24),
      6,
    );

    // Anchored inside the current month rather than "N days ago", so the
    // dashboards read the same whether the app is opened on the 2nd or the
    // 28th. Clamped to today so no sale is dated in the future.
    DateTime thisMonth(int dayOffset) {
      final candidate = DateTime(_now.year, _now.month, 1 + dayOffset);
      return candidate.isAfter(_now) ? _now : candidate;
    }

    _seedSale(
      '06259905',
      DemoOrgs.dealer,
      'Kavita Pawar',
      '98220 11934',
      thisMonth(0),
      12,
    );
    _seedSale(
      '06259906',
      DemoOrgs.dealer,
      'Sachin Thorat',
      '97668 40021',
      thisMonth(1),
      6,
    );
    _seedSale(
      '06259907',
      DemoOrgs.dealer,
      'Nitin Bhosale',
      '90110 87345',
      thisMonth(2),
      12,
    );
    _seedSale(
      '06259878',
      DemoOrgs.dealerJaiKisan,
      'Prakash Sable',
      '99870 22415',
      thisMonth(1),
      12,
    );
    _seedSale(
      '06259879',
      DemoOrgs.dealerJaiKisan,
      'Asha Gaikwad',
      '98330 55178',
      thisMonth(3),
      3,
    );
    _seedSale(
      '06259913',
      DemoOrgs.dealerAnnapurna,
      'Ganesh Wagh',
      '97112 63390',
      thisMonth(2),
      6,
    );
  }

  void _seedSale(
    String serial,
    String orgId,
    String farmer,
    String mobile,
    DateTime soldOn,
    int months,
  ) {
    final row = _rows[serial];
    if (row == null) return;
    row.ownerOrgId = orgId;
    row.status = PumpStatus.sold;
    _salesBySerial[serial] = SaleRecord(
      id: 'SALE-${(++_saleSeq).toString().padLeft(4, '0')}',
      serial: serial,
      dealerOrgId: orgId,
      dealerName: _orgs[orgId]?.name,
      farmerName: farmer,
      farmerMobile: mobile,
      soldOn: soldOn,
      warrantyMonths: months,
      warrantyEnd: addMonths(soldOn, months),
      invoicePath: 'invoice-$serial.jpg',
      invoiceMeta: 'Photo · 1.8 MB',
    );
  }

  void _seedReturns() {
    void add(
      String id,
      String serial,
      String org,
      String reason,
      ReturnStatus status,
      int daysAgo,
    ) {
      _returns[id] = _buildReturn(
        id: id,
        serial: serial,
        dealerOrgId: org,
        reason: reason,
        status: status,
        createdAt: _now.subtract(Duration(days: daysAgo)),
        resolvedAt: status == ReturnStatus.pending
            ? null
            : _now.subtract(Duration(days: daysAgo - 1)),
      );
    }

    add(
      'RTN-0042',
      '06259901',
      DemoOrgs.dealer,
      'Motor winding burnt',
      ReturnStatus.pending,
      6,
    );
    add(
      'RTN-0041',
      '06259871',
      DemoOrgs.dealerJaiKisan,
      'Impeller cracked on install',
      ReturnStatus.pending,
      4,
    );
    add(
      'RTN-0040',
      '06259902',
      DemoOrgs.dealer,
      'Cable joint leaking',
      ReturnStatus.pending,
      3,
    );
    add(
      'RTN-0039',
      '06259911',
      DemoOrgs.dealerAnnapurna,
      'No suction after 2 weeks',
      ReturnStatus.accepted,
      2,
    );
  }

  void _seedNotifications() {
    var seq = 0;
    void add(
      String title,
      String body,
      String kind,
      int daysAgo, {
      String? orgId,
      OrgRole? audience,
    }) {
      _notifications.add(
        _Notification(
          NotificationRecord(
            id: 'NTF-${++seq}',
            title: title,
            body: body,
            kind: kind,
            createdAt: _now.subtract(Duration(days: daysAgo)),
          ),
          orgId: orgId,
          audience: audience,
        ),
      );
    }

    add(
      'Damaged unit escalated',
      'Sai Pump Center escalated 06259901 — motor winding burnt.',
      'red',
      0,
      audience: OrgRole.admin,
    );
    add(
      'Delivery confirmed',
      'Krishna Agri confirmed TRF-2261 · 100 units received.',
      'green',
      1,
      audience: OrgRole.admin,
    );
    add(
      'Transfer awaiting shipment',
      'TRF-2259 to Sahyadri Irrigation has been created for 2 days.',
      'orange',
      2,
      audience: OrgRole.admin,
    );
    add(
      '18 warranties expiring',
      'Units sold with 12-month cover expire this month.',
      'cerulean',
      3,
      audience: OrgRole.admin,
    );
    add(
      'New dealer added',
      'Godavari Pumps added Balaji Agro Agency · DLR-097.',
      'muted',
      10,
      audience: OrgRole.admin,
    );

    add(
      'Stock received',
      '46 units · 06260101 – 06260146 from Krishna Agri.',
      'green',
      8,
      orgId: DemoOrgs.dealer,
    );
    add(
      'Escalation accepted',
      'Admin accepted RTN-0039 · credit note issued.',
      'green',
      2,
      orgId: DemoOrgs.dealer,
    );
    add(
      '4 warranties expire this month',
      'Units sold with 12-month cover.',
      'orange',
      3,
      orgId: DemoOrgs.dealer,
    );
    add(
      'Escalation rejected',
      'RTN-0036 rejected — damage outside warranty terms.',
      'red',
      14,
      orgId: DemoOrgs.dealer,
    );

    add(
      'Incoming transfer shipped',
      'TRF-2264 · 150 units are on their way from Admin.',
      'cerulean',
      1,
      orgId: DemoOrgs.distributor,
    );
    add(
      'Dealer stock low',
      'Balaji Borewell has no units left in stock.',
      'orange',
      4,
      orgId: DemoOrgs.distributor,
    );
  }

  ReturnRecord _buildReturn({
    required String id,
    required String serial,
    required String dealerOrgId,
    required String reason,
    required ReturnStatus status,
    required DateTime createdAt,
    DateTime? resolvedAt,
    String? evidencePath,
  }) {
    final row = _rows[serial];
    final dealer = _orgs[dealerOrgId];
    final distributor = dealer?.parentId == null
        ? null
        : _orgs[dealer!.parentId!];
    // The sale moved to the replacement serial when the unit was swapped, so
    // the warranty details come from whichever serial now carries the cover.
    final sale =
        _salesBySerial[serial] ??
        (row?.replacedBy == null ? null : _salesBySerial[row!.replacedBy!]);

    return ReturnRecord(
      id: id,
      serial: serial,
      dealerOrgId: dealerOrgId,
      dealerName: dealer?.name,
      distributorOrgId: distributor?.id,
      distributorName: distributor?.name,
      reason: reason,
      status: status,
      createdAt: createdAt,
      resolvedAt: resolvedAt,
      replacementSerial: row?.replacedBy,
      evidencePath: evidencePath,
      farmerName: sale?.farmerName,
      farmerMobile: sale?.farmerMobile,
      soldOn: sale?.soldOn,
      warrantyEnd: sale?.warrantyEnd,
      invoicePath: sale?.invoicePath,
      modelLabel: row?.modelLabel,
    );
  }

  // ================================================================ stock ===

  @override
  Future<StockSnapshot> stockFor(String orgId, {int serialSample = 8}) async {
    final held = _inStockOf(orgId)
      ..sort((a, b) => a.serial.compareTo(b.serial));
    if (held.isEmpty) return const StockSnapshot.empty();

    final byDelivery = <String, List<_Row>>{};
    for (final row in held) {
      byDelivery.putIfAbsent(row.transferId ?? '', () => []).add(row);
    }

    final ranges = <StockRange>[];
    for (final entry in byDelivery.entries) {
      ranges.addAll(
        StockSnapshot.groupIntoRanges(
          entry.value.map((r) => r.serial).toList(),
          transferId: entry.key.isEmpty ? null : entry.key,
          receivedOn: entry.value.first.receivedOn,
        ),
      );
    }
    ranges.sort((a, b) {
      final ad = a.receivedOn, bd = b.receivedOn;
      if (ad == null || bd == null) return b.start.compareTo(a.start);
      return bd.compareTo(ad);
    });

    return StockSnapshot(
      total: held.length,
      ranges: ranges,
      serials: held.take(serialSample).map((r) => r.serial).toList(),
    );
  }

  List<_Row> _inStockOf(String orgId) => _rows.values
      .where((r) => r.ownerOrgId == orgId && r.status == PumpStatus.inStock)
      .toList();

  @override
  Future<SerialCheck> checkSerial(
    String serial, {
    required String orgId,
  }) async {
    final row = _rows[serial];
    if (row == null) return SerialCheck.unknown(serial);

    final sale = _salesBySerial[serial];
    if (sale != null || row.status == PumpStatus.sold) {
      return SerialCheck(
        serial: serial,
        verdict: SerialVerdict.alreadySold,
        pump: _toPump(row),
        sale: sale,
      );
    }
    if (row.ownerOrgId != orgId || row.status != PumpStatus.inStock) {
      return SerialCheck(
        serial: serial,
        verdict: SerialVerdict.notYours,
        pump: _toPump(row),
      );
    }
    return SerialCheck(
      serial: serial,
      verdict: SerialVerdict.sellable,
      pump: _toPump(row),
    );
  }

  // ================================================================ sales ===

  @override
  Future<List<SaleRecord>> salesFor(String orgId, {int limit = 50}) async {
    final sales =
        _salesBySerial.values.where((s) => s.dealerOrgId == orgId).toList()
          ..sort((a, b) => b.soldOn.compareTo(a.soldOn));
    return sales.take(limit).toList();
  }

  @override
  Future<SaleRecord?> saleForSerial(String serial) async =>
      _salesBySerial[serial];

  @override
  Future<List<SaleRecord>> networkSales({
    required String orgId,
    required OrgRole role,
    int limit = 100,
  }) async {
    final scope = _dealerScope(orgId, role);
    final sales =
        _salesBySerial.values
            .where((s) => scope.contains(s.dealerOrgId))
            .toList()
          ..sort((a, b) => b.soldOn.compareTo(a.soldOn));
    return sales.take(limit).toList();
  }

  /// Which dealers' activity a caller can see.
  Set<String> _dealerScope(String orgId, OrgRole role) => switch (role) {
    OrgRole.admin =>
      _orgs.values
          .where((o) => o.role == OrgRole.dealer)
          .map((o) => o.id)
          .toSet(),
    OrgRole.distributor =>
      _orgs.values.where((o) => o.parentId == orgId).map((o) => o.id).toSet(),
    OrgRole.dealer => {orgId},
  };

  @override
  Future<SaleRecord> recordSale({
    required String serial,
    required String orgId,
    required String farmerName,
    required String farmerMobile,
    required int warrantyMonths,
    String? invoicePath,
    String? invoiceMeta,
  }) async {
    final row = _rows[serial];

    if (row == null || row.ownerOrgId != orgId) {
      throw const RepositoryException(
        RepoFailureKind.notInStock,
        'That serial is not in your stock.',
      );
    }
    if (_salesBySerial.containsKey(serial) || row.status == PumpStatus.sold) {
      throw const RepositoryException(
        RepoFailureKind.alreadySold,
        'That pump has already been sold.',
      );
    }
    if (row.status != PumpStatus.inStock) {
      throw const RepositoryException(
        RepoFailureKind.notInStock,
        'That serial is not available to sell.',
      );
    }

    final soldOn = DateTime.now();
    final sale = SaleRecord(
      id: 'SALE-${(++_saleSeq).toString().padLeft(4, '0')}',
      serial: serial,
      dealerOrgId: orgId,
      dealerName: _orgs[orgId]?.name,
      farmerName: farmerName.trim(),
      farmerMobile: farmerMobile,
      soldOn: soldOn,
      warrantyMonths: warrantyMonths,
      warrantyEnd: addMonths(soldOn, warrantyMonths),
      invoicePath: invoicePath,
      invoiceMeta: invoiceMeta,
    );

    _salesBySerial[serial] = sale;
    row.status = PumpStatus.sold;
    return sale;
  }

  // ============================================================ dashboard ===

  @override
  Future<DashboardMetrics> metrics({
    required String orgId,
    required OrgRole role,
  }) async {
    final scope = _dealerScope(orgId, role);
    final monthStart = DateTime(_now.year, _now.month);
    final prevStart = DateTime(_now.year, _now.month - 1);

    final scopedSales = _salesBySerial.values.where(
      (s) => scope.contains(s.dealerOrgId),
    );

    final pending = _returns.values.where(
      (r) =>
          r.isPending &&
          (role == OrgRole.admin || scope.contains(r.dealerOrgId)),
    );

    final incoming = _transfers.values.where(
      (t) => t.toOrgId == orgId && t.status == TransferStatus.shipped,
    );

    final networkStock = role == OrgRole.admin
        ? _rows.values.where((r) => r.status == PumpStatus.inStock).length
        : _rows.values
              .where(
                (r) =>
                    r.status == PumpStatus.inStock &&
                    scope.contains(r.ownerOrgId),
              )
              .length;

    final oldest = pending.isEmpty
        ? null
        : pending
              .map((r) => _now.difference(r.createdAt).inDays)
              .reduce((a, b) => a > b ? a : b);

    return DashboardMetrics(
      salesThisMonth: scopedSales
          .where((s) => !s.soldOn.isBefore(monthStart))
          .length,
      salesLastMonth: scopedSales
          .where(
            (s) =>
                !s.soldOn.isBefore(prevStart) && s.soldOn.isBefore(monthStart),
          )
          .length,
      stockOnHand: _inStockOf(orgId).length,
      networkStock: networkStock,
      pendingReturns: pending.length,
      pendingReturnDealers: pending.map((r) => r.dealerOrgId).toSet().length,
      oldestReturnDays: oldest,
      incomingCount: incoming.length,
      incomingUnits: incoming.fold(0, (sum, t) => sum + t.qty),
      dealerCount: role == OrgRole.admin
          ? _orgs.values.where((o) => o.role == OrgRole.dealer).length
          : _orgs.values.where((o) => o.parentId == orgId).length,
      distributorCount: _orgs.values
          .where((o) => o.role == OrgRole.distributor)
          .length,
      stockRangeCount: (await stockFor(orgId)).ranges.length,
    );
  }

  @override
  Future<List<MonthlySales>> salesByMonth({
    required String orgId,
    required OrgRole role,
    int months = 6,
  }) async {
    final scope = _dealerScope(orgId, role);
    final series = <MonthlySales>[];

    for (var back = months - 1; back >= 0; back--) {
      final start = DateTime(_now.year, _now.month - back);
      final end = DateTime(start.year, start.month + 1);
      final count = _salesBySerial.values
          .where(
            (s) =>
                scope.contains(s.dealerOrgId) &&
                !s.soldOn.isBefore(start) &&
                s.soldOn.isBefore(end),
          )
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

  // ======================================================== organizations ===

  @override
  Future<Organization?> organization(String orgId) async => _orgs[orgId];

  @override
  Future<List<OrgSummary>> directory(OrgRole type) async {
    final matches = _orgs.values.where((o) => o.role == type).toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    return matches.map((org) {
      final childIds = _orgs.values
          .where((o) => o.parentId == org.id)
          .map((o) => o.id)
          .toSet();
      final soldScope = org.role == OrgRole.distributor ? childIds : {org.id};

      return OrgSummary(
        org: org,
        stockCount: _inStockOf(org.id).length,
        soldCount: _salesBySerial.values
            .where((s) => soldScope.contains(s.dealerOrgId))
            .length,
        dealerCount: childIds.length,
      );
    }).toList();
  }

  @override
  Future<OrgCreation> createOrganization({
    required OrgRole type,
    required String name,
    required String place,
    required String mobile,
    required String email,
    String? gst,
  }) async {
    final address = email.trim().toLowerCase();

    // The live backend leans on the unique index over auth.users; here the
    // seeded orgs are the only addresses in play, so check them directly. The
    // point is that the demo rejects a duplicate the same way production does,
    // rather than quietly creating a second org on one address.
    if (_orgs.values.any((o) => (o.email ?? '').toLowerCase() == address)) {
      throw const RepositoryException(
        RepoFailureKind.emailTaken,
        'That email already has an account. Use a different address.',
      );
    }

    final id = type == OrgRole.distributor
        ? 'DST-${(_distributorSeq++).toString().padLeft(3, '0')}'
        : 'DLR-${(_dealerSeq++).toString().padLeft(3, '0')}';

    final org = Organization(
      id: id,
      role: type,
      name: name.trim(),
      place: place.trim(),
      mobile: mobile.trim(),
      email: address,
      gst: gst?.trim(),
      parentId: type == OrgRole.distributor
          ? DemoOrgs.admin
          : DemoOrgs.distributor,
    );
    _orgs[id] = org;

    // No account is created and no mail is sent — there is no backend to do
    // either. `simulated` is what stops the confirmation screen claiming a
    // delivery that never happened.
    return OrgCreation(
      org: org,
      email: address,
      inviteSent: true,
      simulated: true,
    );
  }

  @override
  Future<void> resendInvite(String orgId) async {
    // Still checks the org exists, so the demo reports a bad id the same way
    // production does rather than silently succeeding on anything.
    final org = _orgs[orgId];
    if (org == null) {
      throw const RepositoryException(
        RepoFailureKind.notPermitted,
        'Your account is not allowed to do that.',
      );
    }
    if ((org.email ?? '').trim().isEmpty) {
      throw const RepositoryException(
        RepoFailureKind.unavailable,
        'That organization has no email address on it. Add one first.',
      );
    }
    // Nothing to send. The caller's confirmation is the honest limit of what
    // the demo backend can promise.
  }

  @override
  Future<Organization> updateOrganization({
    required String orgId,
    String? name,
    String? place,
    String? mobile,
    String? gst,
  }) async {
    final existing = _orgs[orgId];
    if (existing == null) {
      throw const RepositoryException(
        RepoFailureKind.notPermitted,
        'That organization no longer exists.',
      );
    }

    final updated = existing.copyWith(
      name: name,
      place: place,
      mobile: mobile,
      gst: gst,
    );
    _orgs[orgId] = updated;
    return updated;
  }

  @override
  Future<OrgUsage> organizationUsage(String orgId) async => OrgUsage(
    // Anything physically held: in stock, or swapped out and not yet cleared.
    // Sold units are counted by `sales` instead, so nothing is counted twice.
    stock: _rows.values
        .where((r) => r.ownerOrgId == orgId && r.status != PumpStatus.sold)
        .length,
    sales: _salesBySerial.values.where((s) => s.dealerOrgId == orgId).length,
    transfers: _transfers.values
        .where((t) => t.fromOrgId == orgId || t.toOrgId == orgId)
        .length,
    returns: _returns.values.where((r) => r.dealerOrgId == orgId).length,
    dealers: _orgs.values.where((o) => o.parentId == orgId).length,
  );

  @override
  Future<void> deleteOrganization(String orgId) async {
    if (!_orgs.containsKey(orgId)) return;

    // Re-checked here rather than trusting the caller's earlier read. The role
    // rules (who may delete whom) live in the database policy; this stand-in
    // enforces the invariant that matters to the data — nothing left pointing
    // at a row that is about to disappear.
    final usage = await organizationUsage(orgId);
    if (usage.isNotEmpty) {
      throw RepositoryException(
        RepoFailureKind.notEmpty,
        'Cannot delete — ${usage.blockers.join(', ')} still on record.',
      );
    }
    _orgs.remove(orgId);
  }

  // ============================================================ transfers ===

  @override
  Future<List<TransferRecord>> transfersFrom(
    String orgId, {
    int limit = 50,
  }) async {
    final list = _transfers.values.where((t) => t.fromOrgId == orgId).toList()
      ..sort((a, b) => b.latestAt.compareTo(a.latestAt));
    return list.take(limit).toList();
  }

  @override
  Future<List<TransferRecord>> incomingFor(
    String orgId, {
    int limit = 20,
  }) async {
    final list = _transfers.values.where((t) => t.toOrgId == orgId).toList()
      ..sort((a, b) => b.latestAt.compareTo(a.latestAt));
    return list.take(limit).toList();
  }

  @override
  Future<TransferRecord?> transfer(String transferId) async =>
      _transfers[transferId];

  @override
  Future<TransferRecord> createTransfer({
    required String fromOrgId,
    required String toOrgId,
    required String serialStart,
    required String serialEnd,
    bool markShipped = true,
  }) async {
    final start = int.tryParse(serialStart);
    final end = int.tryParse(serialEnd);
    if (start == null || end == null || end < start) {
      throw const RepositoryException(
        RepoFailureKind.rangeNotOwned,
        'That serial range is not valid.',
      );
    }

    final isAdmin = _orgs[fromOrgId]?.role == OrgRole.admin;
    final id = isAdmin
        ? 'TRF-${_transferSeq++}'
        : 'TRF-D-${(_dealerTransferSeq++).toString().padLeft(4, '0')}';
    final now = DateTime.now();

    if (isAdmin) {
      // Admin is the manufacturer/warehouse of record and is never blocked
      // by who currently holds a serial: anything missing or held elsewhere
      // as in-stock is pulled in. An admin-initiated transfer also skips the
      // created/shipped stopover — there is no separate party who needs to
      // accept delivery, so ownership moves straight to the receiver below.
      // Units already sold, returned or replaced are left alone — that
      // status tracks a farmer's warranty, not a stock limit — so this
      // mirrors create_transfer() in supabase/schema.sql.
      for (var n = start; n <= end; n++) {
        final serial = _fmt(n);
        final row = _rows[serial];
        if (row == null) {
          _rows[serial] = _Row(
            serial: serial,
            ownerOrgId: toOrgId,
            status: PumpStatus.inStock,
          )
            ..transferId = id
            ..receivedOn = now;
        } else if (row.status == PumpStatus.inStock) {
          row
            ..ownerOrgId = toOrgId
            ..transferId = id
            ..receivedOn = now;
        }
      }

      final record = TransferRecord(
        id: id,
        fromOrgId: fromOrgId,
        toOrgId: toOrgId,
        fromName: _orgs[fromOrgId]?.name,
        toName: _orgs[toOrgId]?.name,
        toPlace: _orgs[toOrgId]?.place,
        serialStart: serialStart,
        serialEnd: serialEnd,
        qty: end - start + 1,
        status: TransferStatus.delivered,
        createdAt: now,
        shippedAt: now,
        deliveredAt: now,
      );
      _transfers[id] = record;
      return record;
    } else {
      // Every serial in the range must be held and sellable by the sender.
      for (var n = start; n <= end; n++) {
        final row = _rows[_fmt(n)];
        if (row == null ||
            row.ownerOrgId != fromOrgId ||
            row.status != PumpStatus.inStock) {
          throw const RepositoryException(
            RepoFailureKind.rangeNotOwned,
            'That range includes serials you do not hold. '
            'Check your stock and try a narrower range.',
          );
        }
      }
    }

    final record = TransferRecord(
      id: id,
      fromOrgId: fromOrgId,
      toOrgId: toOrgId,
      fromName: _orgs[fromOrgId]?.name,
      toName: _orgs[toOrgId]?.name,
      toPlace: _orgs[toOrgId]?.place,
      serialStart: serialStart,
      serialEnd: serialEnd,
      qty: end - start + 1,
      status: markShipped ? TransferStatus.shipped : TransferStatus.created,
      createdAt: now,
      shippedAt: markShipped ? now : null,
    );
    _transfers[id] = record;
    return record;
  }

  @override
  Future<TransferRecord> confirmTransfer(
    String transferId, {
    required String orgId,
  }) async {
    final existing = _transfers[transferId];
    if (existing == null || existing.toOrgId != orgId) {
      throw const RepositoryException(
        RepoFailureKind.notPermitted,
        'That transfer is not addressed to you.',
      );
    }
    if (existing.isDelivered) return existing;

    final start = int.parse(existing.serialStart);
    final end = int.parse(existing.serialEnd);
    final now = DateTime.now();

    for (var n = start; n <= end; n++) {
      final row = _rows[_fmt(n)];
      if (row == null || row.ownerOrgId != existing.fromOrgId) continue;
      row.ownerOrgId = existing.toOrgId;
      row.transferId = existing.id;
      row.receivedOn = now;
    }

    final updated = TransferRecord(
      id: existing.id,
      fromOrgId: existing.fromOrgId,
      toOrgId: existing.toOrgId,
      fromName: existing.fromName,
      toName: existing.toName,
      toPlace: existing.toPlace,
      serialStart: existing.serialStart,
      serialEnd: existing.serialEnd,
      qty: existing.qty,
      status: TransferStatus.delivered,
      createdAt: existing.createdAt,
      shippedAt: existing.shippedAt,
      deliveredAt: now,
    );
    _transfers[transferId] = updated;
    return updated;
  }

  // ============================================================== returns ===

  @override
  Future<List<ReturnRecord>> returnsFor({
    required String orgId,
    required OrgRole role,
    int limit = 50,
  }) async {
    final scope = _dealerScope(orgId, role);
    final list =
        _returns.values
            .where(
              (r) => role == OrgRole.admin || scope.contains(r.dealerOrgId),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list.take(limit).toList();
  }

  @override
  Future<ReturnRecord?> returnRecord(String id) async => _returns[id];

  @override
  Future<ReturnRecord> raiseReturn({
    required String orgId,
    required String serial,
    required String reason,
    String? evidencePath,
  }) async {
    final row = _rows[serial];
    if (row == null || row.ownerOrgId != orgId) {
      throw const RepositoryException(
        RepoFailureKind.notInStock,
        'That unit is not held by you.',
      );
    }
    if (_returns.values.any((r) => r.serial == serial && r.isPending)) {
      throw const RepositoryException(
        RepoFailureKind.alreadyEscalated,
        'That unit is already with Admin awaiting a decision.',
      );
    }

    final id = 'RTN-${(_returnSeq++).toString().padLeft(4, '0')}';
    final record = _buildReturn(
      id: id,
      serial: serial,
      dealerOrgId: orgId,
      reason: reason.trim(),
      status: ReturnStatus.pending,
      createdAt: DateTime.now(),
      evidencePath: evidencePath,
    );
    _returns[id] = record;
    return record;
  }

  @override
  Future<ReturnRecord> resolveReturn(String id, {required bool accept}) async {
    final existing = _returns[id];
    if (existing == null) {
      throw const RepositoryException(
        RepoFailureKind.notInStock,
        'That escalation no longer exists.',
      );
    }

    final updated = _buildReturn(
      id: existing.id,
      serial: existing.serial,
      dealerOrgId: existing.dealerOrgId,
      reason: existing.reason,
      status: accept ? ReturnStatus.accepted : ReturnStatus.rejected,
      createdAt: existing.createdAt,
      resolvedAt: DateTime.now(),
      evidencePath: existing.evidencePath,
    );
    _returns[id] = updated;
    return updated;
  }

  @override
  Future<SaleRecord> replaceUnit({
    required String orgId,
    required String damagedSerial,
    required String replacementSerial,
  }) async {
    final sale = _salesBySerial[damagedSerial];
    if (sale == null || sale.dealerOrgId != orgId) {
      throw const RepositoryException(
        RepoFailureKind.notInStock,
        'That serial has no sale recorded under your shop.',
      );
    }

    final replacement = _rows[replacementSerial];
    if (replacement == null ||
        replacement.ownerOrgId != orgId ||
        replacement.status != PumpStatus.inStock) {
      throw const RepositoryException(
        RepoFailureKind.notInStock,
        'That replacement serial is not in your stock.',
      );
    }

    final damaged = _rows[damagedSerial]!;
    damaged.status = PumpStatus.replaced;
    damaged.replacedBy = replacementSerial;
    damaged.replacedOn = DateTime.now();
    replacement.status = PumpStatus.sold;

    // The warranty follows the farmer: same dates, new serial.
    final moved = SaleRecord(
      id: sale.id,
      serial: replacementSerial,
      dealerOrgId: sale.dealerOrgId,
      dealerName: sale.dealerName,
      farmerName: sale.farmerName,
      farmerMobile: sale.farmerMobile,
      soldOn: sale.soldOn,
      warrantyMonths: sale.warrantyMonths,
      warrantyEnd: sale.warrantyEnd,
      invoicePath: sale.invoicePath,
      invoiceMeta: sale.invoiceMeta,
    );
    _salesBySerial.remove(damagedSerial);
    _salesBySerial[replacementSerial] = moved;
    return moved;
  }

  @override
  Future<List<HeldUnit>> damagedHeldBy(String orgId) async {
    final held =
        _rows.values
            .where(
              (r) => r.ownerOrgId == orgId && r.status == PumpStatus.replaced,
            )
            .toList()
          ..sort(
            (a, b) => (b.replacedOn ?? _now).compareTo(a.replacedOn ?? _now),
          );

    return held.map((row) {
      final cover = row.replacedBy == null
          ? null
          : _salesBySerial[row.replacedBy!];
      final swapped = row.replacedOn == null
          ? 'Swapped'
          : 'Swapped ${formatShortDate(row.replacedOn!)}';
      final note = cover == null
          ? swapped
          : '$swapped · warranty to ${cover.warrantyEndLabel}';

      return HeldUnit(
        serial: row.serial,
        note: note,
        escalated: _returns.values.any(
          (r) => r.serial == row.serial && r.isPending,
        ),
      );
    }).toList();
  }

  @override
  Future<List<HeldUnit>> replacementOptions(
    String orgId, {
    int limit = 4,
  }) async {
    final held = _inStockOf(orgId)
      ..sort((a, b) => a.serial.compareTo(b.serial));
    if (held.isEmpty) return const [];

    // The first unit's model is treated as the like-for-like baseline, so the
    // list can call out an upgrade the way the design does.
    final baseline = held.first.modelLabel;
    return held.take(limit).map((row) {
      final suffix = row.modelLabel == baseline ? 'same model' : 'upgrade';
      return HeldUnit(serial: row.serial, note: '${row.modelLabel} · $suffix');
    }).toList();
  }

  // =============================================== lookup and notifications ===

  @override
  Future<SerialTrace> traceSerial(String serial) async {
    final row = _rows[serial];
    if (row == null) return SerialTrace.notFound(serial);

    final steps = <TraceStep>[
      const TraceStep(
        stage: 'Manufactured',
        who: 'Batch 0626 · week 26 line',
      ).withDate(DateTime(2026, 6, 25)),
    ];

    final movements =
        _transfers.values
            .where(
              (t) =>
                  t.isDelivered &&
                  serial.compareTo(t.serialStart) >= 0 &&
                  serial.compareTo(t.serialEnd) <= 0,
            )
            .toList()
          ..sort((a, b) => a.latestAt.compareTo(b.latestAt));

    for (final t in movements) {
      final fromAdmin = _orgs[t.fromOrgId]?.role == OrgRole.admin;
      steps.add(
        TraceStep(
          stage: fromAdmin ? 'Admin → Distributor' : 'Distributor → Dealer',
          who: '${t.toName ?? t.toOrgId} · ${t.id}',
          occurredOn: t.deliveredAt,
        ),
      );
    }

    final sale = _salesBySerial[serial];
    if (sale != null) {
      steps.add(
        TraceStep(
          stage: 'Sold to farmer',
          who: '${sale.farmerName} · ${sale.farmerMobile}',
          occurredOn: sale.soldOn,
        ),
      );
    }
    if (row.status == PumpStatus.replaced && row.replacedBy != null) {
      steps.add(
        TraceStep(
          stage: 'Replaced under warranty',
          who: 'Swapped for ${row.replacedBy}',
          occurredOn: row.replacedOn,
        ),
      );
    }

    return SerialTrace(
      serial: serial,
      exists: true,
      pump: _toPump(row),
      sale: sale,
      steps: steps,
    );
  }

  @override
  Future<List<NotificationRecord>> notificationsFor({
    required String orgId,
    required OrgRole role,
  }) async {
    final list = _addressedTo(orgId, role).map((n) => n.record).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<List<NotificationRecord>> markNotificationsRead({
    required String orgId,
    required OrgRole role,
  }) async {
    final now = DateTime.now();
    for (final n in _addressedTo(orgId, role)) {
      if (n.record.isUnread) n.record = n.record.markRead(now);
    }
    return notificationsFor(orgId: orgId, role: role);
  }

  Iterable<_Notification> _addressedTo(String orgId, OrgRole role) =>
      _notifications.where(
        (n) => n.orgId == orgId || (n.audience != null && n.audience == role),
      );

  Pump _toPump(_Row row) => Pump(
    serial: row.serial,
    ownerOrgId: row.ownerOrgId,
    status: row.status,
    modelLabel: row.modelLabel,
    batch: '0626 · week 26',
    receivedOn: row.receivedOn,
  );
}

extension on TraceStep {
  TraceStep withDate(DateTime when) =>
      TraceStep(stage: stage, who: who, occurredOn: when);
}
