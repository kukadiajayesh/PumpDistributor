import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/metrics.dart';
import '../models/notification_record.dart';
import '../models/organization.dart';
import '../models/product_type.dart';
import '../models/pump.dart';
import '../models/return_record.dart';
import '../models/sale_record.dart';
import '../models/stock.dart';
import '../models/trace.dart';
import '../models/transfer.dart';
import '../util/dates.dart';
import 'pump_repository.dart';

/// Talks to the Postgres schema in `supabase/schema.sql`.
///
/// Reads go straight at the tables and lean on row level security to scope
/// them — a dealer's `select` on `pumps` already only returns its own stock, so
/// there is no client-side filtering to forget. Writes go through the
/// `sell_pump` RPC rather than table inserts, so the ownership check, the
/// already-sold check and both writes happen inside one transaction.
class SupabasePumpRepository implements PumpRepository {
  SupabasePumpRepository(this._client);

  final SupabaseClient _client;

  // ------------------------------------------------------------- realtime ---

  static const _liveTables = [
    'notifications',
    'pumps',
    'transfers',
    'sales',
    'returns',
    'organizations',
    'pump_models',
  ];

  StreamController<void>? _changes;
  RealtimeChannel? _channel;
  Timer? _resubscribe;

  /// One realtime channel for every table the screens read. Row level security
  /// applies to these events, so each session only hears about rows it can
  /// see. Opened on the first listener and closed when the last one leaves
  /// (sign-out), so the next session starts on a fresh channel; a channel
  /// that errors or times out is reopened after a short wait.
  @override
  Stream<void> get changes {
    final existing = _changes;
    if (existing != null) return existing.stream;
    final controller = StreamController<void>.broadcast(
      onListen: _openChannel,
      onCancel: _closeChannel,
    );
    _changes = controller;
    return controller.stream;
  }

  void _openChannel() {
    final controller = _changes;
    if (controller == null || _channel != null) return;
    var channel = _client.channel('app-live-changes');
    for (final table in _liveTables) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) {
          if (!controller.isClosed) controller.add(null);
        },
      );
    }
    _channel = channel
      ..subscribe((status, _) {
        if (status == RealtimeSubscribeStatus.channelError ||
            status == RealtimeSubscribeStatus.timedOut) {
          _resubscribe?.cancel();
          _resubscribe = Timer(const Duration(seconds: 5), () {
            unawaited(_dropChannel());
            if (_changes?.hasListener ?? false) _openChannel();
          });
        } else if (status == RealtimeSubscribeStatus.subscribed) {
          // Anything missed while the channel was down shows up now.
          if (!controller.isClosed) controller.add(null);
        }
      });
  }

  Future<void> _dropChannel() async {
    final channel = _channel;
    _channel = null;
    if (channel != null) await _client.removeChannel(channel);
  }

  Future<void> _closeChannel() async {
    _resubscribe?.cancel();
    _resubscribe = null;
    await _dropChannel();
  }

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
              fromName: r['from_org_name'] as String?,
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
        byModel: await _stockByModel(orgId, total, serialSample),
      );
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  /// On-hand units per product type: one cheap count per catalogue entry, so
  /// it stays correct however many serials the org holds (a plain select would
  /// stop at the API's row cap). Units with no type are the remainder.
  Future<List<StockByModel>> _stockByModel(
    String orgId,
    int total,
    int serialSample,
  ) async {
    final models = await _client.from('pump_models').select('code, label');
    final counted = await Future.wait([
      for (final m in (models as List).cast<Map<String, dynamic>>())
        _client
            .from('pumps')
            .select('serial')
            .eq('owner_org_id', orgId)
            .eq('status', PumpStatus.inStock.wire)
            .eq('model_code', m['code'] as String)
            .limit(1)
            .count(CountOption.exact)
            .then((r) async {
              final rows = r.count == 0
                  ? const <dynamic>[]
                  : await _client
                        .from('pumps')
                        .select('serial')
                        .eq('owner_org_id', orgId)
                        .eq('status', PumpStatus.inStock.wire)
                        .eq('model_code', m['code'] as String)
                        .order('serial')
                        .limit(serialSample);
              return StockByModel(
                code: m['code'] as String,
                label: m['label'] as String,
                count: r.count,
                serials: [
                  for (final row in rows)
                    (row as Map<String, dynamic>)['serial'] as String,
                ],
              );
            }),
    ]);
    final result = counted.where((m) => m.count > 0).toList();
    final typed = result.fold<int>(0, (sum, m) => sum + m.count);
    if (total > typed) {
      final rows = await _client
          .from('pumps')
          .select('serial')
          .eq('owner_org_id', orgId)
          .eq('status', PumpStatus.inStock.wire)
          .isFilter('model_code', null)
          .order('serial')
          .limit(serialSample);
      result.add(
        StockByModel(
          code: '',
          label: 'No product type',
          count: total - typed,
          serials: [
            for (final row in (rows as List))
              (row as Map<String, dynamic>)['serial'] as String,
          ],
        ),
      );
    }
    return result..sort((a, b) => b.count.compareTo(a.count));
  }

  @override
  Future<SerialCheck> checkSerial(
    String serial, {
    required String orgId,
  }) async {
    try {
      final pumpRow = await _client
          .from('pumps')
          .select(
            'serial, owner_org_id, status, batch, received_on, pump_models(label)',
          )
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
  Future<List<SaleRecord>> salesFor(
    String orgId, {
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final rows = await _client
          .from('sales')
          .select('*, organizations!sales_dealer_org_id_fkey(name)')
          .eq('dealer_org_id', orgId)
          .order('sold_on', ascending: false)
          // sold_on is only a date; this puts one day's sales in order.
          .order('created_at', ascending: false)
          // Settles exact ties, so pages never overlap or skip a row.
          .order('id')
          .range(offset, offset + limit - 1);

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
    String? farmerState,
    String? farmerCity,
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
          'p_farmer_state': farmerState,
          'p_farmer_city': farmerCity,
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

  // ============================================================ dashboard ===

  @override
  Future<DashboardMetrics> metrics({
    required String orgId,
    required OrgRole role,
  }) async {
    try {
      // Every figure is computed in one round trip; the function derives the
      // caller's scope from their own profile.
      final row = await _client.rpc('dashboard_metrics');
      final map = (row as Map?)?.cast<String, dynamic>() ?? const {};
      if (map.isEmpty) return const DashboardMetrics.empty();

      int read(String key) => (map[key] as num?)?.toInt() ?? 0;

      return DashboardMetrics(
        salesThisMonth: read('sales_this_month'),
        salesLastMonth: read('sales_last_month'),
        stockOnHand: read('stock_on_hand'),
        networkStock: read('network_stock'),
        pendingReturns: read('pending_returns'),
        pendingReturnDealers: read('pending_return_dealers'),
        oldestReturnDays: (map['oldest_return_days'] as num?)?.toInt(),
        dealerCount: read('dealer_count'),
        distributorCount: read('distributor_count'),
        stockRangeCount: read('stock_range_count'),
      );
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<MonthlySales>> salesByMonth({
    required String orgId,
    required OrgRole role,
    int months = 6,
  }) async {
    try {
      final rows = await _client.rpc(
        'sales_by_month',
        params: {'p_months': months},
      );
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(MonthlySales.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  // ======================================================== organizations ===

  @override
  Future<Organization?> organization(String orgId) async {
    try {
      final row = await _client
          .from('organizations')
          .select()
          .eq('id', orgId)
          .maybeSingle();
      return row == null ? null : Organization.fromJson(row);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<OrgSummary>> directory(OrgRole type) async {
    try {
      final rows = await _client.rpc(
        'org_directory',
        params: {'p_type': type.wire},
      );
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(OrgSummary.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  /// Goes through the `invite-org` edge function rather than the
  /// `create_organization` RPC directly, because onboarding is three writes
  /// that have to succeed together: the organization row, its auth user, and
  /// its profile. The function still calls that same RPC with the caller's own
  /// JWT, so the admin/distributor role checks inside it continue to apply —
  /// the service-role key only ever touches `auth.admin` and `profiles`.
  ///
  /// The account is created with no password at all; what the function mails is
  /// a single-use link to set one.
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
    try {
      final response = await _client.functions.invoke(
        'invite-org',
        body: {
          'mode': 'create',
          'type': type.wire,
          'name': name,
          'place': place,
          'mobile': mobile,
          'email': address,
          'gst': gst,
        },
      );

      final data = (response.data as Map).cast<String, dynamic>();
      return OrgCreation(
        org: Organization.fromJson(
          (data['org'] as Map).cast<String, dynamic>(),
        ),
        email: data['email'] as String? ?? address,
        inviteSent: data['emailSent'] as bool? ?? false,
        note: data['note'] as String?,
      );
    } on FunctionException catch (e) {
      throw _translateFunction(e);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  /// Same function, `resend` mode. Only the org id is sent: the function reads
  /// the address off the record itself, so this cannot be used to mail a login
  /// link somewhere of the caller's choosing.
  ///
  /// Unlike [createOrganization], a delivery failure here *is* an error — there
  /// is no new record to report on, and the whole point of the call was the
  /// mail.
  @override
  Future<void> resendInvite(String orgId) async {
    try {
      final response = await _client.functions.invoke(
        'invite-org',
        body: {'mode': 'resend', 'orgId': orgId},
      );

      final data = (response.data as Map?)?.cast<String, dynamic>();
      if (data?['emailSent'] != true) {
        throw RepositoryException(
          RepoFailureKind.unavailable,
          (data?['note'] as String?) ?? 'Could not send that invite.',
        );
      }
    } on FunctionException catch (e) {
      throw _translateFunction(e);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<Organization> updateOrganization({
    required String orgId,
    String? name,
    String? place,
    String? mobile,
    String? gst,
    String? avatarPath,
  }) async {
    // No RPC needed: the `organizations_update` policy already scopes this to
    // admin, the org itself, and the parent distributor. Only the editable
    // columns are sent, so the policy's breadth cannot be used to move an org
    // to another parent or change its type.
    final patch = <String, dynamic>{
      if (name != null) 'name': name.trim(),
      if (place != null) 'place': place.trim(),
      if (mobile != null) 'mobile': mobile.trim(),
      if (gst != null) 'gst': gst.trim().isEmpty ? null : gst.trim(),
      if (avatarPath != null)
        'avatar_path': avatarPath.isEmpty ? null : avatarPath,
    };

    try {
      final row = await _client
          .from('organizations')
          .update(patch)
          .eq('id', orgId)
          .select()
          .maybeSingle();

      if (row == null) {
        throw const RepositoryException(
          RepoFailureKind.notPermitted,
          'You do not have permission to edit that organization.',
        );
      }
      return Organization.fromJson(row);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<OrgEmailUpdate> updateOrganizationEmail({
    required String orgId,
    required String email,
  }) async {
    final address = email.trim().toLowerCase();
    try {
      final response = await _client.functions.invoke(
        'invite-org',
        body: {'mode': 'update_email', 'orgId': orgId, 'email': address},
      );
      final data = (response.data as Map?)?.cast<String, dynamic>() ?? {};
      return OrgEmailUpdate(
        email: data['email'] as String? ?? address,
        linkSent: data['emailSent'] as bool? ?? false,
        note: data['note'] as String?,
      );
    } on FunctionException catch (e) {
      throw _translateFunction(e);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<OrgUsage> organizationUsage(String orgId) async {
    try {
      final row = await _client.rpc(
        'organization_usage',
        params: {'p_org_id': orgId},
      );
      return OrgUsage.fromJson(_single(row));
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  /// Goes through the `invite-org` edge function, `delete` mode, rather than
  /// the `delete_organization` RPC directly: that RPC can only remove
  /// `organizations`/`profiles`/`notifications` rows, and has no reach into
  /// `auth.users`. Without the edge function's service-role step, a deleted
  /// org's email stays wedged in `auth.users` and recreating it comes back
  /// `EMAIL_TAKEN`. The function still runs `delete_organization` with the
  /// caller's own JWT, so its role and emptiness checks apply unchanged.
  @override
  Future<void> deleteOrganization(String orgId) async {
    try {
      await _client.functions.invoke(
        'invite-org',
        body: {'mode': 'delete', 'orgId': orgId},
      );
    } on FunctionException catch (e) {
      throw _translateFunction(e);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  // ============================================================ transfers ===

  static const _transferSelect =
      '*, to_org:organizations!transfers_to_org_id_fkey(name, place, mobile, gst), '
      'from_org:organizations!transfers_from_org_id_fkey(name), '
      'pump_models(label)';

  @override
  Future<List<TransferRecord>> transfersFrom(
    String orgId, {
    int limit = 50,
  }) async {
    try {
      final rows = await _client
          .from('transfers')
          .select(_transferSelect)
          .eq('from_org_id', orgId)
          .order('created_at', ascending: false)
          .limit(limit);
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(TransferRecord.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<TransferRecord>> transfersTo(
    String orgId, {
    int limit = 50,
  }) async {
    try {
      final rows = await _client
          .from('transfers')
          .select(_transferSelect)
          .eq('to_org_id', orgId)
          .order('created_at', ascending: false)
          .limit(limit);
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(TransferRecord.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<TransferRecord?> transfer(String transferId) async {
    try {
      final row = await _client
          .from('transfers')
          .select(_transferSelect)
          .eq('id', transferId)
          .maybeSingle();
      return row == null ? null : TransferRecord.fromJson(row);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<TransferRecord> createTransfer({
    required String fromOrgId,
    required String toOrgId,
    required String serialStart,
    required String serialEnd,
    String? invoicePath,
    String? invoiceMeta,
  }) async {
    try {
      // fromOrgId is not sent: create_transfer() takes the sender from the
      // caller's profile, so a client cannot ship another org's stock.
      final row = await _client.rpc(
        'create_transfer',
        params: {
          'p_to_org': toOrgId,
          'p_serial_start': serialStart,
          'p_serial_end': serialEnd,
          if (invoicePath != null) 'p_invoice_path': invoicePath,
          if (invoiceMeta != null) 'p_invoice_meta': invoiceMeta,
        },
      );
      return TransferRecord.fromJson(_single(row));
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<TransferRecord>> createTransferBatch({
    required String fromOrgId,
    required String toOrgId,
    required List<TransferRangeInput> ranges,
    String? invoicePath,
    String? invoiceMeta,
  }) async {
    try {
      final rows = await _client.rpc(
        'create_transfer_batch',
        params: {
          'p_to_org': toOrgId,
          'p_ranges': ranges.map((r) => r.toJson()).toList(),
          'p_invoice_path': invoicePath,
          'p_invoice_meta': invoiceMeta,
        },
      );
      final list = rows is List ? rows : [rows];
      return list
          .cast<Map>()
          .map((m) => TransferRecord.fromJson(m.cast<String, dynamic>()))
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  // ======================================================== product types ===

  @override
  Future<List<ProductType>> productTypes() async {
    try {
      final rows = await _client.from('pump_models').select().order('label');
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(ProductType.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<ProductType> createProductType({
    required String label,
    double? hp,
    int? stages,
  }) async {
    // The code is the primary key every pump and transfer points at, so it is
    // generated once and never edited; the label is what people see.
    final code =
        'PT-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()}';
    try {
      final row = await _client
          .from('pump_models')
          .insert({
            'code': code,
            'label': label.trim(),
            'hp': hp,
            'stages': stages,
          })
          .select()
          .single();
      return ProductType.fromJson(row);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<ProductType> updateProductType({
    required String code,
    required String label,
    double? hp,
    int? stages,
  }) async {
    try {
      final row = await _client
          .from('pump_models')
          .update({'label': label.trim(), 'hp': hp, 'stages': stages})
          .eq('code', code)
          .select()
          .maybeSingle();
      if (row == null) {
        throw const RepositoryException(
          RepoFailureKind.notPermitted,
          'Only Admin can edit product types.',
        );
      }
      return ProductType.fromJson(row);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<void> deleteProductType(String code) async {
    try {
      final rows = await _client
          .from('pump_models')
          .delete()
          .eq('code', code)
          .select('code');
      if ((rows as List).isEmpty) {
        throw const RepositoryException(
          RepoFailureKind.notPermitted,
          'Only Admin can delete product types.',
        );
      }
    } on PostgrestException catch (e) {
      if (e.code == '23503') {
        throw const RepositoryException(
          RepoFailureKind.notEmpty,
          'This product type is used by pumps or sales, so it cannot be deleted.',
        );
      }
      throw _translate(e);
    }
  }

  // ================================================================ files ===

  static const _uploadsBucket = 'app-uploads';

  @override
  Future<String> uploadFile({
    required String orgId,
    required String kind,
    required Uint8List bytes,
    required String filename,
  }) async {
    final safe = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '$orgId/$kind/${DateTime.now().millisecondsSinceEpoch}_$safe';
    try {
      await _client.storage
          .from(_uploadsBucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
      return path;
    } on StorageException catch (e) {
      throw RepositoryException(RepoFailureKind.unavailable, e.message);
    }
  }

  @override
  Future<Uint8List> downloadFile(String path) async {
    try {
      return await _client.storage.from(_uploadsBucket).download(path);
    } on StorageException catch (e) {
      throw RepositoryException(RepoFailureKind.unavailable, e.message);
    }
  }

  static const _invoiceBucket = 'transfer-invoices';

  @override
  Future<String> uploadTransferInvoice({
    required String fromOrgId,
    required String toOrgId,
    required Uint8List bytes,
    required String filename,
  }) async {
    // Path encodes both sides of the movement so the storage.objects RLS
    // policy can check it without a transfers row existing yet — the file
    // has to be uploaded before create_transfer() runs, since its resulting
    // path is one of that RPC's params.
    final path =
        '$fromOrgId/$toOrgId/${DateTime.now().millisecondsSinceEpoch}_$filename';
    try {
      await _client.storage
          .from(_invoiceBucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );
      return path;
    } on StorageException catch (e) {
      throw RepositoryException(RepoFailureKind.unavailable, e.message);
    }
  }

  @override
  Future<Uint8List> downloadTransferInvoice(String path) async {
    try {
      return await _client.storage.from(_invoiceBucket).download(path);
    } on StorageException catch (e) {
      throw RepositoryException(RepoFailureKind.unavailable, e.message);
    }
  }

  // ============================================================== returns ===

  static const _returnSelect =
      '*, dealer:organizations!returns_dealer_org_id_fkey(name, parent_id), '
      'to_org:organizations!returns_to_org_id_fkey(name)';

  /// The sale cannot be embedded: `returns.serial` points at `pumps`, not at
  /// `sales`, so the two are only related transitively through the serial and
  /// PostgREST has no foreign key to walk. One follow-up query fills it in,
  /// keyed the same way the embed was.
  ///
  /// A resolved swap leaves no match here — `replace_unit` repoints the sale at
  /// the replacement serial — which is what the detail screen already renders
  /// as "No sale record for this serial".
  Future<List<Map<String, dynamic>>> _withSales(
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return rows;

    final serials = rows.map((r) => r['serial']).whereType<String>().toSet();
    if (serials.isEmpty) return rows;

    final saleRows = await _client
        .from('sales')
        .select(
          'serial, farmer_name, farmer_mobile, sold_on, warranty_end, '
          'invoice_path',
        )
        .inFilter('serial', serials.toList());

    final bySerial = <String, Map<String, dynamic>>{
      for (final row in (saleRows as List).cast<Map<String, dynamic>>())
        row['serial'] as String: row,
    };

    // `returns.model_code` has no foreign key either, so the product-type
    // label is looked up the same way. Without it every return listed "—".
    final codes = rows.map((r) => r['model_code']).whereType<String>().toSet();
    final labelByCode = <String, String>{};
    if (codes.isNotEmpty) {
      final modelRows = await _client
          .from('pump_models')
          .select('code, label')
          .inFilter('code', codes.toList());
      for (final m in (modelRows as List).cast<Map<String, dynamic>>()) {
        final label = m['label'] as String?;
        if (label != null) labelByCode[m['code'] as String] = label;
      }
    }

    // The dealer's distributor, for "Under distributor" on the detail page.
    // Looked up by id rather than embedded: `organizations.parent_id` points
    // at its own table, and PostgREST can't tell parent from children there.
    final parentIds = rows
        .map(
          (r) => r['dealer'] is Map ? (r['dealer'] as Map)['parent_id'] : null,
        )
        .whereType<String>()
        .toSet();
    final nameById = <String, String>{};
    if (parentIds.isNotEmpty) {
      final orgRows = await _client
          .from('organizations')
          .select('id, name')
          .inFilter('id', parentIds.toList());
      for (final o in (orgRows as List).cast<Map<String, dynamic>>()) {
        nameById[o['id'] as String] = o['name'] as String;
      }
    }

    return [
      for (final row in rows)
        {
          ...row,
          'sale': bySerial[row['serial']],
          if (row['dealer'] is Map &&
              nameById[(row['dealer'] as Map)['parent_id']] != null)
            'distributor_name': nameById[(row['dealer'] as Map)['parent_id']],
          if (row['model_label'] == null &&
              labelByCode[row['model_code']] != null)
            'model_label': labelByCode[row['model_code']],
        },
    ];
  }

  @override
  Future<List<ReturnRecord>> returnsFor({
    required String orgId,
    required OrgRole role,
    int limit = 50,
  }) async {
    try {
      // No explicit org filter: RLS already limits the rows to what this role
      // may see, so admin gets the whole queue and a dealer gets only its own.
      final rows = await _client
          .from('returns')
          .select(_returnSelect)
          .order('created_at', ascending: false)
          .limit(limit);
      final withSales = await _withSales(
        (rows as List).cast<Map<String, dynamic>>(),
      );
      return withSales.map(ReturnRecord.fromJson).toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<ReturnRecord?> returnRecord(String id) async {
    try {
      final row = await _client
          .from('returns')
          .select(_returnSelect)
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      final withSales = await _withSales([row]);
      return ReturnRecord.fromJson(withSales.single);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<ReturnRecord> raiseReturn({
    required String orgId,
    required String serial,
    required String reason,
    String? evidencePath,
  }) async {
    try {
      final row = await _client.rpc(
        'raise_return',
        params: {
          'p_serial': serial,
          'p_reason': reason,
          'p_evidence_path': evidencePath,
        },
      );
      return ReturnRecord.fromJson(_single(row));
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<ReturnRecord>> returnFaulty({
    required String orgId,
    required List<String> serials,
    String? evidencePath,
  }) async {
    try {
      final rows = await _client.rpc(
        'return_faulty',
        params: {'p_serials': serials, 'p_evidence_path': evidencePath},
      );
      final list = rows is List ? rows : [rows];
      return list
          .cast<Map>()
          .map((m) => ReturnRecord.fromJson(m.cast<String, dynamic>()))
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<ReplacementsReady>> replacementsReady(String orgId) async {
    try {
      final rows = await _client.rpc('replacements_ready');
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(ReplacementsReady.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<ReplacementUnit>> replacementUnits(String orgId) async {
    try {
      // received_via is the transfer a unit last arrived on.
      final rows = await _client
          .from('pumps')
          .select(
            'serial, model_code, '
            'via:transfers!pumps_received_via_fk!inner('
            'is_replacement, replaces_model)',
          )
          .eq('owner_org_id', orgId)
          .eq('status', PumpStatus.inStock.wire)
          .eq('via.is_replacement', true)
          .order('serial');
      return [
        for (final row in (rows as List).cast<Map<String, dynamic>>())
          ReplacementUnit(
            serial: row['serial'] as String,
            modelCode: row['model_code'] as String?,
            replacesModel:
                (row['via'] as Map)['replaces_model'] as String? ?? '',
          ),
      ];
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<FaultyPending>> faultyPending(String orgId) async {
    try {
      final rows = await _client.rpc('faulty_pending');
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(FaultyPending.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<FaultyOwed>> faultyOwed(String orgId) async {
    try {
      final rows = await _client.rpc('faulty_owed');
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(FaultyOwed.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<ReturnRecord> resolveReturn(String id, {required bool accept}) async {
    try {
      final row = await _client.rpc(
        'resolve_return',
        params: {'p_id': id, 'p_accept': accept},
      );
      return ReturnRecord.fromJson(_single(row));
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<SaleRecord> replaceUnit({
    required String orgId,
    required String damagedSerial,
    required String replacementSerial,
  }) async {
    try {
      final row = await _client.rpc(
        'replace_unit',
        params: {
          'p_damaged_serial': damagedSerial,
          'p_replacement_serial': replacementSerial,
        },
      );
      return SaleRecord.fromJson(_single(row));
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<HeldUnit>> damagedHeldBy(String orgId) async {
    try {
      final rows = await _client
          .from('pumps')
          .select('serial, replaced_by, replaced_on')
          .eq('owner_org_id', orgId)
          .eq('status', PumpStatus.replaced.wire)
          .order('replaced_on', ascending: false);

      final units = (rows as List).cast<Map<String, dynamic>>();
      if (units.isEmpty) return const [];

      // One follow-up query resolves the warranty each swapped unit used to
      // carry, via the serial that took it over.
      final replacements = units
          .map((u) => u['replaced_by'])
          .whereType<String>()
          .toList();
      final cover = <String, DateTime>{};
      if (replacements.isNotEmpty) {
        final saleRows = await _client
            .from('sales')
            .select('serial, warranty_end')
            .inFilter('serial', replacements);
        for (final row in (saleRows as List).cast<Map<String, dynamic>>()) {
          cover[row['serial'] as String] = DateTime.parse(
            row['warranty_end'] as String,
          );
        }
      }

      // Any return at all counts — once raised, a claim is resolved in the
      // same step (see AppState.submitEscalation), so it's never actually
      // 'pending' by the time this query runs.
      final open = await _client
          .from('returns')
          .select('serial')
          .eq('dealer_org_id', orgId);
      final escalated = (open as List)
          .map((r) => (r as Map<String, dynamic>)['serial'] as String)
          .toSet();

      return units.map((u) {
        final serial = u['serial'] as String;
        final on = u['replaced_on'] == null
            ? null
            : DateTime.parse(u['replaced_on'] as String);
        final end = cover[u['replaced_by']];
        final swapped = on == null
            ? 'Swapped'
            : 'Swapped ${formatShortDate(on)}';
        return HeldUnit(
          serial: serial,
          note: end == null
              ? swapped
              : '$swapped · warranty to ${formatLongDate(end)}',
          escalated: escalated.contains(serial),
        );
      }).toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<HeldUnit>> replacementOptions(
    String orgId, {
    int limit = 500,
  }) async {
    try {
      final rows = await _client
          .from('pumps')
          .select('serial, pump_models(label)')
          .eq('owner_org_id', orgId)
          .eq('status', PumpStatus.inStock.wire)
          .order('serial')
          .limit(limit);

      final list = (rows as List).cast<Map<String, dynamic>>();
      if (list.isEmpty) return const [];

      String labelOf(Map<String, dynamic> row) {
        final model = row['pump_models'];
        return model is Map ? (model['label'] as String? ?? '—') : '—';
      }

      final baseline = labelOf(list.first);
      return list.map((row) {
        final label = labelOf(row);
        return HeldUnit(
          serial: row['serial'] as String,
          note: '$label · ${label == baseline ? 'same model' : 'upgrade'}',
        );
      }).toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  // ================================================ lookup & notifications ===

  @override
  Future<SerialTrace> traceSerial(String serial) async {
    try {
      // serial_lookup() follows a warranty swap in both directions and works
      // for a faulty unit that has since moved up the chain, which a direct
      // `pumps` select (scoped by RLS to current holders) cannot see.
      final lookup = await _client.rpc(
        'serial_lookup',
        params: {'p_serial': serial},
      );
      if (lookup == null) return SerialTrace.notFound(serial);
      final map = (lookup as Map).cast<String, dynamic>();

      final historyRows = await _client.rpc(
        'serial_history',
        params: {'p_serial': serial},
      );

      final steps = (historyRows as List)
          .cast<Map<String, dynamic>>()
          .map(
            (r) => TraceStep(
              stage: r['stage'] as String,
              who: r['who'] as String? ?? '',
              occurredOn: r['occurred_on'] == null
                  ? null
                  : DateTime.parse(r['occurred_on'] as String),
            ),
          )
          .toList();

      DateTime? date(String key) =>
          map[key] == null ? null : DateTime.parse(map[key] as String);
      final sale = map['sale'] is Map
          ? SaleRecord.fromJson((map['sale'] as Map).cast<String, dynamic>())
          : null;

      return SerialTrace(
        serial: serial,
        exists: true,
        pump: Pump.fromJson(map),
        sale: sale,
        steps: steps,
        replacedBy: map['replaced_by'] as String?,
        replacedOn: date('replaced_on'),
        replacedFrom: map['replaced_from'] as String?,
        replacedFromOn: date('replaced_from_on'),
      );
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<SaleRecord>> networkSales({
    required String orgId,
    required OrgRole role,
    int limit = 100,
    int offset = 0,
  }) async {
    try {
      // RLS scopes this: admin sees every sale, a distributor sees its
      // dealers', a dealer sees only its own.
      final rows = await _client
          .from('sales')
          .select('*, organizations!sales_dealer_org_id_fkey(name)')
          .order('sold_on', ascending: false)
          // sold_on is only a date; this puts one day's sales in order.
          .order('created_at', ascending: false)
          // Settles exact ties, so pages never overlap or skip a row.
          .order('id')
          .range(offset, offset + limit - 1);
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(SaleRecord.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<NotificationRecord>> notificationsFor({
    required String orgId,
    required OrgRole role,
  }) async {
    try {
      // RLS already scopes this table, but the query said nothing about who it
      // was for — so an admin (who can see every org) got the whole table back
      // instead of their own notifications. Mirror the policy explicitly.
      final rows = await _client
          .from('notifications')
          .select()
          .or('org_id.eq.$orgId,audience.eq.${role.wire}')
          .order('created_at', ascending: false)
          .limit(50);
      return (rows as List)
          .cast<Map<String, dynamic>>()
          .map(NotificationRecord.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<List<NotificationRecord>> markNotificationsRead({
    required String orgId,
    required OrgRole role,
  }) async {
    try {
      await _client
          .from('notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .or('org_id.eq.$orgId,audience.eq.${role.wire}')
          .isFilter('read_at', null);
    } on PostgrestException catch (e) {
      throw _translate(e);
    }
    return notificationsFor(orgId: orgId, role: role);
  }

  @override
  Future<void> registerFcmToken(String token) async {
    // Swallowed rather than thrown: a device that cannot register its token
    // still works, it just does not buzz, and there is no screen this belongs
    // on. It is logged so a silent pipeline is at least traceable.
    try {
      await _client.rpc('register_fcm_token', params: {'p_token': token});
    } catch (e) {
      debugPrint('SupabasePumpRepository: could not register FCM token: $e');
    }
  }

  @override
  Future<void> unregisterFcmToken(String token) async {
    try {
      await _client.rpc('unregister_fcm_token', params: {'p_token': token});
    } catch (e) {
      debugPrint('SupabasePumpRepository: could not release FCM token: $e');
    }
  }

  /// Postgres functions that `returns <table>` come back as a bare object,
  /// but a `returns setof` shape arrives as a single-element list.
  Map<String, dynamic> _single(dynamic value) => value is List
      ? (value.first as Map).cast<String, dynamic>()
      : (value as Map).cast<String, dynamic>();

  /// Maps the sentinel messages raised by the Postgres functions onto the
  /// failure kinds the UI switches on.
  RepositoryException _translate(PostgrestException e) {
    final raw = '${e.message} ${e.details ?? ''}';

    // Ahead of the generic 23505 mapping below, which reads as "already sold".
    if (raw.contains('organizations_name_idx')) {
      return const RepositoryException(
        RepoFailureKind.nameTaken,
        'Another organization already uses that name. Choose a different one.',
      );
    }

    if (raw.contains('REPLACEMENT_NOT_RECEIVED')) {
      return const RepositoryException(
        RepoFailureKind.rangeNotOwned,
        'Admin has not sent you enough replacement units of that type yet. '
        'Send replacements once they arrive from Admin.',
      );
    }
    if (raw.contains('SALE_ALREADY_REPLACED')) {
      return const RepositoryException(
        RepoFailureKind.notInStock,
        'This sale has already had its one warranty replacement.',
      );
    }
    if (raw.contains('REPLACEMENT_EXCEEDS_OWED')) {
      return const RepositoryException(
        RepoFailureKind.rangeNotOwned,
        'More replacement units than the faulty units this buyer returned. '
        'Remove some replacement serials.',
      );
    }
    if (raw.contains('REPLACEMENT_TYPE_MISMATCH')) {
      return const RepositoryException(
        RepoFailureKind.rangeNotOwned,
        'Replacements must be the same product type as the faulty units.',
      );
    }
    if (raw.contains('RANGE_TYPE_MISMATCH')) {
      return const RepositoryException(
        RepoFailureKind.rangeNotOwned,
        'Some serials in that range are a different product type. '
        'Check the product type for each range.',
      );
    }
    if (raw.contains('TYPE_REQUIRED')) {
      return const RepositoryException(
        RepoFailureKind.unavailable,
        'Pick a product type for every serial range.',
      );
    }
    if (raw.contains('NOTHING_TO_RETURN')) {
      return const RepositoryException(
        RepoFailureKind.unavailable,
        'Pick at least one faulty unit to return.',
      );
    }
    if (raw.contains('ALREADY_ESCALATED')) {
      return const RepositoryException(
        RepoFailureKind.alreadyEscalated,
        'That unit is already with Admin awaiting a decision.',
      );
    }
    if (raw.contains('ALREADY_SOLD') || e.code == '23505') {
      return const RepositoryException(
        RepoFailureKind.alreadySold,
        'That pump has already been sold.',
      );
    }
    if (raw.contains('RANGE_NOT_OWNED') || raw.contains('RANGE_INVALID')) {
      return const RepositoryException(
        RepoFailureKind.serialsUnavailable,
        'This sale includes serials you do not hold. '
        'Check the ranges and replacement serials against your stock.',
      );
    }
    if (raw.contains('ADMIN_ONLY') ||
        raw.contains('NOT_ALLOWED') ||
        e.code == '42501') {
      return const RepositoryException(
        RepoFailureKind.notPermitted,
        'Your account is not allowed to do that.',
      );
    }
    if (raw.contains('NOT_IN_STOCK') ||
        raw.contains('NOT_YOURS') ||
        raw.contains('NOT_YOUR_UNIT') ||
        raw.contains('NOT_SOLD_BY_YOU') ||
        raw.contains('REPLACEMENT_NOT_IN_STOCK')) {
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
    return const RepositoryException(
      RepoFailureKind.unavailable,
      'Could not reach the server. Check your connection and try again.',
    );
  }

  /// Edge functions signal failure with an HTTP status and a JSON body, not a
  /// Postgres error code, so they need their own mapping. The `code` in the
  /// body is authoritative; the status is the fallback for anything that fell
  /// over before the handler could answer (a cold start timing out, the
  /// function not being deployed).
  RepositoryException _translateFunction(FunctionException e) {
    final details = e.details;
    final body = details is Map ? details.cast<String, dynamic>() : null;
    final code = body?['code'] as String?;
    final message = body?['message'] as String?;

    // Ahead of the bare-status fallbacks below: these all also answer 409/400,
    // and the status alone would file them under the wrong kind.
    if (code == 'NO_ACCOUNT' || code == 'NO_EMAIL') {
      return RepositoryException(
        RepoFailureKind.unavailable,
        message ?? 'That organization cannot be sent an invite.',
      );
    }
    if (code == 'EMAIL_LOCKED') {
      return RepositoryException(
        RepoFailureKind.emailLocked,
        message ??
            'This user has already set a password, so the email can no longer be changed.',
      );
    }
    if (code == 'ORG_NOT_EMPTY') {
      return RepositoryException(
        RepoFailureKind.notEmpty,
        message ?? 'That organization still has records against it.',
      );
    }
    if (code == 'NAME_TAKEN') {
      return RepositoryException(
        RepoFailureKind.nameTaken,
        message ??
            'Another organization already uses that name. Choose a different one.',
      );
    }
    if (code == 'EMAIL_TAKEN' || e.status == 409) {
      return RepositoryException(
        RepoFailureKind.emailTaken,
        message ??
            'That email already has an account. Use a different address.',
      );
    }
    if (code == 'NOT_ALLOWED' || code == 'ADMIN_ONLY' || e.status == 403) {
      return const RepositoryException(
        RepoFailureKind.notPermitted,
        'Your account is not allowed to do that.',
      );
    }
    if (code == 'NOT_AUTHENTICATED' || e.status == 401) {
      return const RepositoryException(
        RepoFailureKind.notAuthenticated,
        'Your session has expired. Sign in again.',
      );
    }
    if (code == 'INVALID_INPUT' || e.status == 400) {
      return RepositoryException(
        RepoFailureKind.unavailable,
        message ?? 'Those details were rejected. Check them and try again.',
      );
    }
    return const RepositoryException(
      RepoFailureKind.unavailable,
      'Could not complete that request. Check your connection and try again.',
    );
  }
}
