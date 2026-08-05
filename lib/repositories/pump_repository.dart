import '../models/pump.dart';
import '../models/sale_record.dart';
import '../models/stock.dart';

/// Why a write failed, in terms the UI can turn into a message. Mirrors the
/// exceptions raised by the `sell_pump` Postgres function.
enum RepoFailureKind {
  /// Serial unknown, owned by someone else, or not in a sellable state.
  notInStock,

  /// A sale already exists for this serial.
  alreadySold,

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
}
