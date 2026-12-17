import '../util/dates.dart';

/// Values match the Postgres `return_status` enum; the wire strings double as
/// the status-pill labels.
enum ReturnStatus {
  pending('pending'),
  accepted('accepted'),
  rejected('rejected');

  const ReturnStatus(this.wire);
  final String wire;

  static ReturnStatus fromWire(String? value) => switch (value) {
    'accepted' => ReturnStatus.accepted,
    'rejected' => ReturnStatus.rejected,
    _ => ReturnStatus.pending,
  };
}

/// A damaged unit escalated by a dealer for Admin to accept or reject.
class ReturnRecord {
  const ReturnRecord({
    required this.id,
    required this.serial,
    required this.dealerOrgId,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.dealerName,
    this.distributorName,
    this.distributorOrgId,
    this.farmerName,
    this.farmerMobile,
    this.soldOn,
    this.warrantyEnd,
    this.modelLabel,
    this.replacementSerial,
    this.evidencePath,
    this.invoicePath,
    this.resolvedAt,
    this.fromOrgId,
    this.toOrgId,
    this.toName,
    this.modelCode,
  });

  final String id;
  final String serial;
  final String dealerOrgId;
  final String? dealerName;
  final String? distributorOrgId;
  final String? distributorName;
  final String reason;
  final ReturnStatus status;
  final DateTime createdAt;
  final DateTime? resolvedAt;
  final String? replacementSerial;
  final String? evidencePath;

  /// One hop up the chain: dealer -> distributor, distributor -> admin. Null
  /// [toOrgId] on escalations recorded before the return chain existed.
  final String? fromOrgId;
  final String? toOrgId;
  final String? toName;
  final String? modelCode;

  // Joined from the original sale, for the detail screen header.
  final String? farmerName;
  final String? farmerMobile;
  final DateTime? soldOn;
  final DateTime? warrantyEnd;
  final String? modelLabel;
  final String? invoicePath;

  String get ageLabel => relativeLabel(createdAt);

  bool get isPending => status == ReturnStatus.pending;
  bool get isAccepted => status == ReturnStatus.accepted;

  /// `Sold Mar 14, 2026 · warranty to Mar 14, 2027`
  String get saleSummary {
    if (soldOn == null) return 'No sale record for this serial';
    final sold = 'Sold ${formatLongDate(soldOn!)}';
    return warrantyEnd == null
        ? sold
        : '$sold · warranty to ${formatLongDate(warrantyEnd!)}';
  }

  String get dealerLine => [
    dealerName ?? dealerOrgId,
    dealerOrgId,
  ].where((e) => e.isNotEmpty).join(' · ');

  String get distributorLine => distributorName == null
      ? '—'
      : '$distributorName · ${distributorOrgId ?? ''}'.trim();

  String get farmerLine =>
      farmerName == null ? '—' : '$farmerName · ${farmerMobile ?? ''}'.trim();

  factory ReturnRecord.fromJson(Map<String, dynamic> json) {
    final dealer = json['dealer'] ?? json['organizations'];
    final sale = json['sale'] ?? json['sales'];
    final saleMap = sale is List
        ? (sale.isEmpty ? null : sale.first as Map)
        : sale as Map?;

    return ReturnRecord(
      id: json['id'] as String,
      serial: json['serial'] as String,
      dealerOrgId: json['dealer_org_id'] as String,
      dealerName: dealer is Map
          ? dealer['name'] as String?
          : json['dealer_name'] as String?,
      distributorOrgId: dealer is Map
          ? dealer['parent_id'] as String?
          : json['distributor_org_id'] as String?,
      distributorName: json['distributor_name'] as String?,
      reason: json['reason'] as String,
      status: ReturnStatus.fromWire(json['status'] as String?),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      resolvedAt: json['resolved_at'] == null
          ? null
          : DateTime.parse(json['resolved_at'] as String).toLocal(),
      replacementSerial: json['replacement_serial'] as String?,
      evidencePath: json['evidence_path'] as String?,
      farmerName: saleMap?['farmer_name'] as String?,
      farmerMobile: saleMap?['farmer_mobile'] as String?,
      soldOn: saleMap?['sold_on'] == null
          ? null
          : DateTime.parse(saleMap!['sold_on'] as String),
      warrantyEnd: saleMap?['warranty_end'] == null
          ? null
          : DateTime.parse(saleMap!['warranty_end'] as String),
      invoicePath: saleMap?['invoice_path'] as String?,
      modelLabel:
          json['model_label'] as String? ??
          (json['pump_models'] is Map
              ? (json['pump_models'] as Map)['label'] as String?
              : null),
      fromOrgId: json['from_org_id'] as String?,
      toOrgId: json['to_org_id'] as String?,
      toName: json['to_org'] is Map
          ? (json['to_org'] as Map)['name'] as String?
          : json['to_name'] as String?,
      modelCode: json['model_code'] as String?,
    );
  }
}
