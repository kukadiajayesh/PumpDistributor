import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/pump.dart';
import '../models/sale_record.dart';
import '../models/stock.dart';
import 'pump_repository.dart';

/// Talks to the Postgres schema in `supabase/schema.sql`.
///
/// Reads go straight at the tables and lean on row level security to scope
/// them — a dealer's `select` on `pumps` already only returns its own stock, so
/// there is no client-side filtering to forget. Writes go through the
/// `sell_pump` RPC rather than table inserts, so the ownership check, the
/// already-sold check and both writes happen inside one transaction.
class SupabasePumpRepository implements PumpRepository {
  const SupabasePumpRepository(this._client);

  final SupabaseClient _client;

  // ---------------------------------------------------------------- reads ---

  @override
  Future<StockSnapshot> stockFor(String orgId, {int serialSample = 8}) async {
    try {
      // stock_ranges() collapses serials into contiguous blocks server-side,
      // so this stays cheap regardless of how much stock the org holds. The
      // total falls out of the block sizes, which saves a separate count.
      final rangeRows = await _client.rpc(
        'stock_ranges',
        params: {'p_org_id': orgId},
      );

      final ranges = (rangeRows as List)
          .cast<Map<String, dynamic>>()
          .map(
            (r) => StockRange(
              start: r['range_start'] as String,
              end: r['range_end'] as String,
              count: (r['qty'] as num).toInt(),
              transferId: r['transfer_id'] as String?,
              receivedOn: r['received_on'] == null
                  ? null
                  : DateTime.parse(r['received_on'] as String),
            ),
          )
          .toList();

      if (ranges.isEmpty) return const StockSnapshot.empty();

      final total = ranges.fold<int>(0, (sum, r) => sum + r.count);

      final sampleRows = await _client
          .from('pumps')
          .select('serial')
          .eq('owner_org_id', orgId)
          .eq('status', PumpStatus.inStock.wire)
          .order('serial')
          .limit(serialSample);

      return StockSnapshot(
        total: total,
        ranges: ranges,
        serials: (sampleRows as List)
            .map((r) => (r as Map<String, dynamic>)['serial'] as String)
            .toList(),
      );
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<SerialCheck> checkSerial(String serial, {required String orgId}) async {
    try {
      final pumpRow = await _client
          .from('pumps')
          .select('serial, owner_org_id, status, batch, received_on, pump_models(label)')
          .eq('serial', serial)
          .maybeSingle();

      // RLS also hides pumps outside the caller's scope, so a null row means
      // "not yours" just as much as "does not exist" — both are shown to the
      // dealer the same way.
      if (pumpRow == null) return SerialCheck.unknown(serial);

      final pump = Pump.fromJson(pumpRow);
      final sale = await saleForSerial(serial);

      if (sale != null || pump.status == PumpStatus.sold) {
        return SerialCheck(
          serial: serial,
          verdict: SerialVerdict.alreadySold,
          pump: pump,
          sale: sale,
        );
      }

      if (pump.ownerOrgId != orgId || pump.status != PumpStatus.inStock) {
        return SerialCheck(
          serial: serial,
          verdict: SerialVerdict.notYours,
          pump: pump,
        );
      }

      return SerialCheck(
        serial: serial,
        verdict: SerialVerdict.sellable,
        pump: pump,
      );
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<SaleRecord>> salesFor(String orgId, {int limit = 50}) async {
    try {
      final rows = await _client
          .from('sales')
          .select('*, organizations!sales_dealer_org_id_fkey(name)')
          .eq('dealer_org_id', orgId)
          .order('sold_on', ascending: false)
          .limit(limit);

      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(SaleRecord.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<SaleRecord?> saleForSerial(String serial) async {
    try {
      final row = await _client
          .from('sales')
          .select('*, organizations!sales_dealer_org_id_fkey(name)')
          .eq('serial', serial)
          .maybeSingle();

      return row == null ? null : SaleRecord.fromJson(row);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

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
    try {
      // orgId is deliberately not sent: sell_pump() resolves the seller from
      // the caller's own profile, so a client cannot record a sale against
      // another dealer's stock by tampering with the request.
      final row = await _client.rpc(
        'sell_pump',
        params: {
          'p_serial': serial,
          'p_farmer_name': farmerName,
          'p_farmer_mobile': farmerMobile,
          'p_warranty_months': warrantyMonths,
          'p_invoice_path': invoicePath,
          'p_invoice_meta': invoiceMeta,
        },
      );

      final map = row is List
          ? (row.first as Map<String, dynamic>)
          : (row as Map<String, dynamic>);
      return SaleRecord.fromJson(map);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  /// Maps the sentinel messages raised by the Postgres functions onto the
  /// failure kinds the UI switches on.
  RepositoryException _translate(PostgrestException e) {
    final raw = '${e.message} ${e.details ?? ''}';

    if (raw.contains('ALREADY_SOLD') || e.code == '23505') {
      return const RepositoryException(
        RepoFailureKind.alreadySold,
        'That pump has already been sold.',
      );
    }
    if (raw.contains('NOT_IN_STOCK') || raw.contains('NOT_YOURS')) {
      return const RepositoryException(
        RepoFailureKind.notInStock,
        'That serial is not in your stock.',
      );
    }
    if (raw.contains('NOT_AUTHENTICATED') || e.code == '28000') {
      return const RepositoryException(
        RepoFailureKind.notAuthenticated,
        'Your session has expired. Sign in again.',
      );
    }
    return RepositoryException(
      RepoFailureKind.unavailable,
      'Could not reach the server. Check your connection and try again.',
    );
  }
}
