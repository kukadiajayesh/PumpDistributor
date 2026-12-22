import '../util/dates.dart';

/// A completed sale: the moment a serial leaves the chain and a warranty
/// starts. One row per serial — `sales.serial` is UNIQUE in Postgres.
class SaleRecord {
  const SaleRecord({
    required this.id,
    required this.serial,
    required this.dealerOrgId,
    required this.farmerName,
    required this.farmerMobile,
    required this.soldOn,
    required this.warrantyMonths,
    required this.warrantyEnd,
    this.dealerName,
    this.invoicePath,
    this.invoiceMeta,
    this.farmerState,
    this.farmerCity,
    this.submittedAt,
  });

  final String id;
  final String serial;
  final String dealerOrgId;
  final String? dealerName;
  final String farmerName;
  final String farmerMobile;
  final DateTime soldOn;
  final int warrantyMonths;
  final DateTime warrantyEnd;
  final String? invoicePath;
  final String? invoiceMeta;
  final String? farmerState;
  final String? farmerCity;

  /// When the entry was submitted (as opposed to [soldOn], which is a date).
  final DateTime? submittedAt;

  String? get submittedLabel =>
      submittedAt == null ? null : formatDateTime(submittedAt!);

  /// `Pune, Maharashtra`, or null when neither was recorded.
  String? get placeLabel {
    final parts = [
      farmerCity,
      farmerState,
    ].whereType<String>().where((p) => p.trim().isNotEmpty);
    return parts.isEmpty ? null : parts.join(', ');
  }

  /// Covered through the whole of the end day, as the serial lookup counts it.
  bool get warrantyActive => daysUntil(warrantyEnd) >= 0;

  String get soldOnLabel => formatLongDate(soldOn);
  String get warrantyEndLabel => formatLongDate(warrantyEnd);

  factory SaleRecord.fromJson(Map<String, dynamic> json) => SaleRecord(
    id: json['id'].toString(),
    serial: json['serial'] as String,
    dealerOrgId: json['dealer_org_id'] as String,
    // Present when the query selects the joined organization row.
    dealerName: json['organizations'] is Map
        ? (json['organizations'] as Map)['name'] as String?
        : json['dealer_name'] as String?,
    farmerName: json['farmer_name'] as String,
    farmerMobile: json['farmer_mobile'] as String,
    soldOn: DateTime.parse(json['sold_on'] as String),
    warrantyMonths: (json['warranty_months'] as num).toInt(),
    warrantyEnd: DateTime.parse(json['warranty_end'] as String),
    invoicePath: json['invoice_path'] as String?,
    invoiceMeta: json['invoice_meta'] as String?,
    farmerState: json['farmer_state'] as String?,
    farmerCity: json['farmer_city'] as String?,
    submittedAt: json['created_at'] == null
        ? null
        : DateTime.tryParse(json['created_at'] as String),
  );
}
