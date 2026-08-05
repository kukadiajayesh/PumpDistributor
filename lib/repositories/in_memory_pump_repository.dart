import '../models/pump.dart';
import '../models/sale_record.dart';
import '../models/stock.dart';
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
  _Row({
    required this.serial,
    required this.ownerOrgId,
    required this.status,
  });

  final String serial;
  String ownerOrgId;
  PumpStatus status;
  String? transferId;
  DateTime? receivedOn;
}

/// In-memory stand-in for the Postgres schema, seeded to match
/// `supabase/seed.sql` exactly — same organizations, same serial ranges, same
/// six historic sales, same on-hand counts (46 / 28 / 12 / 0).
///
/// This is the default repository, which is what lets the app run and the
/// widget tests pass with no Supabase project configured. It enforces the same
/// invariants the database does — in particular a serial cannot be sold twice —
/// so the demo behaves like the real thing rather than merely looking like it.
class InMemoryPumpRepository implements PumpRepository {
  InMemoryPumpRepository() {
    _seed();
  }

  final Map<String, _Row> _rows = {};
  final Map<String, SaleRecord> _salesBySerial = {};
  int _saleSeq = 0;

  // ---------------------------------------------------------------- seed ---

  static const _firstSerial = 6259451;
  static const _lastSerial = 6260540;

  static String _fmt(int n) => n.toString().padLeft(8, '0');

  void _seed() {
    for (var n = _firstSerial; n <= _lastSerial; n++) {
      final serial = _fmt(n);
      _rows[serial] = _Row(
        serial: serial,
        ownerOrgId: DemoOrgs.admin,
        status: PumpStatus.inStock,
      );
    }

    // Distributor's delivered windows.
    _assign(6259451, 6259650, DemoOrgs.distributor, 'TRF-2258', DateTime(2026, 7, 18));
    _assign(6259851, 6259950, DemoOrgs.distributor, 'TRF-2240', DateTime(2026, 7, 1));
    _assign(6260001, 6260340, DemoOrgs.distributor, 'TRF-2262', DateTime(2026, 7, 27));

    // Dealer allocations carved out of the distributor's stock.
    _assign(6260101, 6260146, DemoOrgs.dealer, 'TRF-D-0881', DateTime(2026, 7, 28));
    _assign(6260147, 6260174, DemoOrgs.dealerJaiKisan, 'TRF-D-0882', DateTime(2026, 7, 26));
    _assign(6260175, 6260186, DemoOrgs.dealerAnnapurna, 'TRF-D-0883', DateTime(2026, 7, 24));

    // Historic sales. The serials sit with the dealer that sold them, marked
    // sold, so they never count as stock but still resolve for warranty checks.
    _seedSale('06260014', DemoOrgs.dealer, 'Sai Pump Center', 'Ramesh Patil',
        '98604 22317', DateTime(2026, 7, 12), 12);
    _seedSale('06260011', DemoOrgs.dealer, 'Sai Pump Center', 'Sunita Jadhav',
        '97655 10298', DateTime(2026, 7, 10), 6);
    _seedSale('06260008', DemoOrgs.dealerJaiKisan, 'Jai Kisan Traders', 'Vikas Shinde',
        '99224 77410', DateTime(2026, 7, 8), 12);
    _seedSale('06259912', DemoOrgs.dealerAnnapurna, 'Annapurna Agro', 'Anil Deshmukh',
        '90495 66123', DateTime(2026, 7, 3), 3);
    _seedSale('06259904', DemoOrgs.dealer, 'Sai Pump Center', 'Mangal Kale',
        '98811 30945', DateTime(2026, 6, 28), 12);
    _seedSale('06259877', DemoOrgs.dealerJaiKisan, 'Jai Kisan Traders', 'Dattatray More',
        '97300 55218', DateTime(2026, 6, 24), 6);
  }

  void _assign(int from, int to, String org, String transferId, DateTime received) {
    for (var n = from; n <= to; n++) {
      final row = _rows[_fmt(n)];
      if (row == null) continue;
      row.ownerOrgId = org;
      row.transferId = transferId;
      row.receivedOn = received;
    }
  }

  void _seedSale(
    String serial,
    String orgId,
    String dealerName,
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
      dealerName: dealerName,
      farmerName: farmer,
      farmerMobile: mobile,
      soldOn: soldOn,
      warrantyMonths: months,
      warrantyEnd: addMonths(soldOn, months),
    );
  }

  // ---------------------------------------------------------------- reads ---

  @override
  Future<StockSnapshot> stockFor(String orgId, {int serialSample = 8}) async {
    final held =
        _rows.values
            .where((r) => r.ownerOrgId == orgId && r.status == PumpStatus.inStock)
            .toList()
          ..sort((a, b) => a.serial.compareTo(b.serial));

    if (held.isEmpty) return const StockSnapshot.empty();

    // Group by the delivery the serials arrived on, then into contiguous runs
    // inside each delivery, so the UI can label a block with its transfer.
    final byDelivery = <String, List<_Row>>{};
    for (final row in held) {
      byDelivery.putIfAbsent(row.transferId ?? '', () => []).add(row);
    }

    final ranges = <StockRange>[];
    for (final entry in byDelivery.entries) {
      final rows = entry.value;
      ranges.addAll(
        StockSnapshot.groupIntoRanges(
          rows.map((r) => r.serial).toList(),
          transferId: entry.key.isEmpty ? null : entry.key,
          receivedOn: rows.first.receivedOn,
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

  @override
  Future<SerialCheck> checkSerial(String serial, {required String orgId}) async {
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

  // --------------------------------------------------------------- writes ---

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

  Pump _toPump(_Row row) => Pump(
    serial: row.serial,
    ownerOrgId: row.ownerOrgId,
    status: row.status,
    modelLabel: 'V4 · 1.5 HP · 12 stage',
    batch: '0626 · week 26',
    receivedOn: row.receivedOn,
  );
}
