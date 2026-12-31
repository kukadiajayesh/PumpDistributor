import 'dart:typed_data';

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

/// Why a write failed, in terms the UI can turn into a message. Mirrors the
/// exceptions raised by the `sell_pump` Postgres function.
enum RepoFailureKind {
  /// Serial unknown, owned by someone else, or not in a sellable state.
  notInStock,

  /// A sale already exists for this serial.
  alreadySold,

  /// Some serial in the requested range is not held by the sender.
  rangeNotOwned,

  /// The server refused a sale because of its serials, not its counts: they
  /// are not the sender's own unsold stock.
  serialsUnavailable,

  /// An open escalation already exists for this unit.
  alreadyEscalated,

  /// The caller's role does not permit this write.
  notPermitted,

  /// An organization was asked to be deleted while records still reference it.
  notEmpty,

  /// The email offered for a new organization already has a login account.
  emailTaken,

  /// Another organization already has that name.
  nameTaken,

  /// No session, or the session's profile has no organization.
  notAuthenticated,

  /// A user who has already set a password keeps their email: it is their login.
  emailLocked,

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
  /// Fires whenever data this session can see changes on the server, so
  /// screens can refresh without the user reopening the app.
  Stream<void> get changes;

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
    String? farmerState,
    String? farmerCity,
  });

  /// Sales made by [orgId], newest first, [limit] at a time from [offset].
  Future<List<SaleRecord>> salesFor(
    String orgId, {
    int limit = 50,
    int offset = 0,
  });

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

  /// Onboards a distributor (admin only) or a dealer (admin or distributor),
  /// creates a login account for it with **no password**, and emails that
  /// account a single-use link for choosing one.
  ///
  /// [email] is required because it is the only channel the link goes out on.
  /// No password is ever generated: until the recipient opens the link and
  /// chooses one, the account cannot be signed into at all.
  ///
  /// Throws [RepoFailureKind.emailTaken] when the address already has an
  /// account, in which case nothing is written. A delivery failure is *not* an
  /// exception: the organization and its login still exist, and the result
  /// comes back with [OrgCreation.inviteSent] false — recoverable with
  /// [resendInvite].
  Future<OrgCreation> createOrganization({
    required OrgRole type,
    required String name,
    required String place,
    required String mobile,
    required String email,
    String? gst,
  });

  /// Re-issues the set-password link for an organization that already exists,
  /// to the address on its record.
  ///
  /// The links are single-use and short-lived, so this is the ordinary remedy
  /// for one that expired, was never delivered, or was consumed by a mail
  /// scanner. Admin may re-issue for any organization; a distributor only for
  /// its own dealers — enforced server-side, and surfaced as
  /// [RepoFailureKind.notPermitted].
  ///
  /// Throws [RepoFailureKind.unavailable] when the organization has no login
  /// account behind it or no address to send to.
  Future<void> resendInvite(String orgId);

  /// Corrects an organization's details. Id, type and parent stay fixed: every
  /// sale and transfer points at the org by id, so changing those would orphan
  /// recorded history.
  ///
  /// [name] is editable — nothing joins on it, so a rename breaks no record.
  /// It is displayed rather than referenced, which does mean past transfers and
  /// sales will show the new name: right for a typo or a rebrand, wrong if the
  /// business has actually changed hands. That call belongs to whoever is
  /// renaming it, so the repository allows it.
  ///
  /// Omitted arguments are left alone; an empty [gst] clears it.
  Future<Organization> updateOrganization({
    required String orgId,
    String? name,
    String? place,
    String? mobile,
    String? gst,
    String? avatarPath,
  });

  /// Changes the email of an organization whose owner has never signed in,
  /// and mails a fresh set-password link to the new address.
  ///
  /// Throws [RepoFailureKind.emailLocked] once a password has been set, and
  /// [RepoFailureKind.emailTaken] when the address belongs to another account.
  Future<OrgEmailUpdate> updateOrganizationEmail({
    required String orgId,
    required String email,
  });

  /// What still references [orgId]. All-zero means it can be deleted.
  Future<OrgUsage> organizationUsage(String orgId);

  /// Removes an organization that nothing references.
  ///
  /// Throws [RepoFailureKind.notEmpty] when any record still points at it —
  /// re-checked here rather than trusted from a prior [organizationUsage], so
  /// a sale landing between the two cannot be orphaned.
  Future<void> deleteOrganization(String orgId);

  // ------------------------------------------------------------ transfers ---

  /// Transfers [orgId] has sent, newest first.
  Future<List<TransferRecord>> transfersFrom(String orgId, {int limit = 50});

  /// Transfers [orgId] has received, newest first — backs the read-only
  /// "Incoming stock" screens (distributor and dealer).
  Future<List<TransferRecord>> transfersTo(String orgId, {int limit = 50});

  /// One transfer by id.
  Future<TransferRecord?> transfer(String transferId);

  /// Records a movement of [serialStart]–[serialEnd] to another organization.
  /// Ownership moves in this same call — there is no separate confirmation
  /// step.
  ///
  /// Throws [RepoFailureKind.rangeNotOwned] when any serial in the range is
  /// not held and sellable by [fromOrgId].
  Future<TransferRecord> createTransfer({
    required String fromOrgId,
    required String toOrgId,
    required String serialStart,
    required String serialEnd,
    String? invoicePath,
    String? invoiceMeta,
  });

  /// Sends several ranges to [toOrgId] in one step, each with its own product
  /// type. Either every range goes, or none does.
  Future<List<TransferRecord>> createTransferBatch({
    required String fromOrgId,
    required String toOrgId,
    required List<TransferRangeInput> ranges,
    String? invoicePath,
    String? invoiceMeta,
  });

  // -------------------------------------------------------- product types ---

  Future<List<ProductType>> productTypes();

  Future<ProductType> createProductType({
    required String label,
    double? hp,
    int? stages,
  });

  Future<ProductType> updateProductType({
    required String code,
    required String label,
    double? hp,
    int? stages,
  });

  /// Throws [RepoFailureKind.notEmpty] while any pump or sale uses the type.
  Future<void> deleteProductType(String code);

  // ---------------------------------------------------------------- files ---

  /// Uploads a sale invoice or faulty-unit photo under [orgId]'s folder and
  /// returns its stored path.
  Future<String> uploadFile({
    required String orgId,
    required String kind,
    required Uint8List bytes,
    required String filename,
  });

  Future<Uint8List> downloadFile(String path);

  /// Uploads a (already-compressed) invoice photo ahead of [createTransfer],
  /// returning the stored path to pass in as `invoicePath`. Object storage
  /// is keyed by both orgs so its own access policy can be checked from the
  /// path alone, without a transfers row existing yet.
  Future<String> uploadTransferInvoice({
    required String fromOrgId,
    required String toOrgId,
    required Uint8List bytes,
    required String filename,
  });

  /// Fetches a previously uploaded invoice photo for viewing.
  Future<Uint8List> downloadTransferInvoice(String path);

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

  /// Returns faulty units one level up the chain: dealer to its distributor,
  /// distributor to admin. No approval step.
  Future<List<ReturnRecord>> returnFaulty({
    required String orgId,
    required List<String> serials,
    String? evidencePath,
  });

  /// Replacements the caller still owes, per sender and product type.
  Future<List<FaultyOwed>> faultyOwed(String orgId);

  /// Replacement units Admin sent the caller (a distributor) that it can
  /// still pass on to its dealers, per product type.
  Future<List<ReplacementsReady>> replacementsReady(String orgId);

  /// The replacement units behind [replacementsReady]: serials Admin sent
  /// [orgId] as replacements that are still in its stock.
  Future<List<ReplacementUnit>> replacementUnits(String orgId);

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

  /// A dealer's warranty swaps per product type: faulty units sent to its
  /// distributor against replacements received back. Empty for other roles.
  Future<List<FaultyPending>> faultyPending(String orgId);

  /// In-stock serials offered as replacements, annotated with their model.
  Future<List<HeldUnit>> replacementOptions(String orgId, {int limit = 500});

  // ---------------------------------------------------- lookup & activity ---

  /// Full chain of custody plus warranty status for one serial.
  Future<SerialTrace> traceSerial(String serial);

  /// Sales across everything [role] can see, for the admin and distributor
  /// sales screens.
  Future<List<SaleRecord>> networkSales({
    required String orgId,
    required OrgRole role,
    int limit = 100,
    int offset = 0,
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

  /// Registers this device's FCM token against the signed-in user, taking it
  /// away from whoever held it last so the previous user's notifications stop
  /// arriving here.
  Future<void> registerFcmToken(String token);

  /// Releases this device's token on sign-out. Must run *before* the session
  /// is torn down — the server identifies the row by the caller's own id.
  Future<void> unregisterFcmToken(String token);
}
