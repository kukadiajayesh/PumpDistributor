import '../models/metrics.dart';
import '../models/notification_record.dart';
import '../models/organization.dart';
import '../models/pump.dart';
import '../models/return_record.dart';
import '../models/sale_record.dart';
import '../models/stock.dart';
import '../models/trace.dart';
import '../models/transfer.dart';

/// Why a write failed, in terms the UI can turn into a message. Mirrors the
/// exceptions raised by the `sell_pump` Postgres function.
enum RepoFailureKind {
  /// Serial unknown, owned by someone else, or not in a sellable state.
  notInStock,

  /// A sale already exists for this serial.
  alreadySold,

  /// Some serial in the requested range is not held by the sender.
  rangeNotOwned,

  /// An open escalation already exists for this unit.
  alreadyEscalated,

  /// The caller's role does not permit this write.
  notPermitted,

  /// No session, or the session's profile has no organization.
  notAuthenticated,

  /// Connectivity or server-side failure.
  unavailable,
}

class RepositoryException implements Exception {
  const RepositoryException(this.kind, this.message);

  final RepoFailureKind kind;
  final String message;

  @override
  String toString() => 'RepositoryException($kind): $message';
}

/// Everything the screens need from the database, expressed in domain terms.
///
/// Two implementations exist: [InMemoryPumpRepository], which is the default
/// and keeps the app (and the widget tests) working with no backend
/// configured, and `SupabasePumpRepository` for a real project. Screens depend
/// only on this interface.
abstract class PumpRepository {
  /// Sellable serials held by [orgId]. [serialSample] caps how many individual
  /// serials come back for the picker chips; [StockSnapshot.total] is always
  /// the full count.
  Future<StockSnapshot> stockFor(String orgId, {int serialSample = 8});

  /// Whether [orgId] may sell [serial] right now, and why not if it may not.
  Future<SerialCheck> checkSerial(String serial, {required String orgId});

  /// Records a sale and takes the serial out of stock, atomically.
  ///
  /// Throws [RepositoryException] with [RepoFailureKind.notInStock] or
  /// [RepoFailureKind.alreadySold] when the serial is not sellable.
  Future<SaleRecord> recordSale({
    required String serial,
    required String orgId,
    required String farmerName,
    required String farmerMobile,
    required int warrantyMonths,
    String? invoicePath,
    String? invoiceMeta,
  });

  /// Sales made by [orgId], newest first.
  Future<List<SaleRecord>> salesFor(String orgId, {int limit = 50});

  /// Warranty lookup by serial, across the whole network the caller can see.
  /// Returns null when the serial has never been sold.
  Future<SaleRecord?> saleForSerial(String serial);

  // ------------------------------------------------------------ dashboard ---

  /// Headline numbers for [orgId] as seen by [role].
  Future<DashboardMetrics> metrics({
    required String orgId,
    required OrgRole role,
  });

  /// Sales per calendar month for the reports chart, oldest first.
  Future<List<MonthlySales>> salesByMonth({
    required String orgId,
    required OrgRole role,
    int months = 6,
  });

  // -------------------------------------------------------- organizations ---

  /// One organization by id, or null when it is outside the caller's scope.
  Future<Organization?> organization(String orgId);

  /// Every organization of [type] the caller can see, with stock/sales counts.
  Future<List<OrgSummary>> directory(OrgRole type);

  /// Onboards a distributor (admin only) or a dealer (admin or distributor).
  Future<Organization> createOrganization({
    required OrgRole type,
    required String name,
    required String place,
    required String mobile,
    String? gst,
  });

  // ------------------------------------------------------------ transfers ---

  /// Transfers [orgId] has sent, newest first.
  Future<List<TransferRecord>> transfersFrom(String orgId, {int limit = 50});

  /// Transfers addressed to [orgId] that it has not yet taken delivery of,
  /// plus recently confirmed ones.
  Future<List<TransferRecord>> incomingFor(String orgId, {int limit = 20});

  /// One transfer by id.
  Future<TransferRecord?> transfer(String transferId);

  /// Records a movement of [serialStart]–[serialEnd] to another organization.
  ///
  /// Throws [RepoFailureKind.rangeNotOwned] when any serial in the range is
  /// not held and sellable by [fromOrgId].
  Future<TransferRecord> createTransfer({
    required String fromOrgId,
    required String toOrgId,
    required String serialStart,
    required String serialEnd,
    bool markShipped = true,
  });

  /// Receiver confirms delivery, which is what actually moves ownership.
  Future<TransferRecord> confirmTransfer(String transferId, {required String orgId});

  // -------------------------------------------------------------- returns ---

  /// Escalations visible to [orgId] in [role] — admin sees the whole queue.
  Future<List<ReturnRecord>> returnsFor({
    required String orgId,
    required OrgRole role,
    int limit = 50,
  });

  Future<ReturnRecord?> returnRecord(String id);

  /// Dealer escalates a damaged unit it holds.
  Future<ReturnRecord> raiseReturn({
    required String orgId,
    required String serial,
    required String reason,
    String? evidencePath,
  });

  /// Admin accepts or rejects an escalation.
  Future<ReturnRecord> resolveReturn(String id, {required bool accept});

  /// Swaps a faulty unit for one from the dealer's own stock, carrying the
  /// original warranty end date across to the new serial.
  Future<SaleRecord> replaceUnit({
    required String orgId,
    required String damagedSerial,
    required String replacementSerial,
  });

  /// Units the dealer swapped out and still holds — the escalation candidates.
  Future<List<HeldUnit>> damagedHeldBy(String orgId);

  /// In-stock serials offered as replacements, annotated with their model.
  Future<List<HeldUnit>> replacementOptions(String orgId, {int limit = 4});

  // ---------------------------------------------------- lookup & activity ---

  /// Full chain of custody plus warranty status for one serial.
  Future<SerialTrace> traceSerial(String serial);

  /// Sales across everything [role] can see, for the admin and distributor
  /// sales screens.
  Future<List<SaleRecord>> networkSales({
    required String orgId,
    required OrgRole role,
    int limit = 100,
  });

  Future<List<NotificationRecord>> notificationsFor({
    required String orgId,
    required OrgRole role,
  });

  /// Stamps `read_at` on everything currently addressed to this org/role.
  /// Returns the refreshed list so the caller does not need a second round
  /// trip to clear the unread badge.
  Future<List<NotificationRecord>> markNotificationsRead({
    required String orgId,
    required OrgRole role,
  });
}
