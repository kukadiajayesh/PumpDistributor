import '../util/dates.dart';

/// Where a transfer has got to. Values match the Postgres `transfer_status`
/// enum, and the wire strings double as the labels the status pills render.
enum TransferStatus {
  created('created'),
  shipped('shipped'),
  delivered('delivered');

  const TransferStatus(this.wire);
  final String wire;

  static TransferStatus fromWire(String? value) => switch (value) {
    'shipped' => TransferStatus.shipped,
    'delivered' => TransferStatus.delivered,
    _ => TransferStatus.created,
  };
}

/// A movement of a serial range between two organizations.
class TransferRecord {
  const TransferRecord({
    required this.id,
    required this.fromOrgId,
    required this.toOrgId,
    required this.serialStart,
    required this.serialEnd,
    required this.qty,
    required this.status,
    required this.createdAt,
    this.fromName,
    this.toName,
    this.toPlace,
    this.shippedAt,
    this.deliveredAt,
  });

  final String id;
  final String fromOrgId;
  final String toOrgId;
  final String? fromName;
  final String? toName;
  final String? toPlace;
  final String serialStart;
  final String serialEnd;
  final int qty;
  final TransferStatus status;
  final DateTime createdAt;
  final DateTime? shippedAt;
  final DateTime? deliveredAt;

  String get rangeLabel => '$serialStart – $serialEnd';

  /// The most advanced milestone reached, which is the date the list rows show.
  DateTime get latestAt => deliveredAt ?? shippedAt ?? createdAt;

  String get dateLabel => formatShortDate(latestAt);

  /// Ready to render on its own — `Shipped Jul 24` or `Not shipped yet` —
  /// rather than something a caller has to prefix.
  String get shippedSummary => shippedAt == null
      ? 'Not shipped yet'
      : 'Shipped ${formatShortDate(shippedAt!)}';

  bool get isDelivered => status == TransferStatus.delivered;
  bool get isAwaitingShipment => status == TransferStatus.created;

  /// Confirmable by the receiver only once the sender has shipped it.
  bool get canConfirm => status == TransferStatus.shipped;

  /// First [count] serials in the range, for the serial-chip previews.
  List<String> sampleSerials([int count = 12]) {
    final start = int.tryParse(serialStart);
    if (start == null) return const [];
    final take = count < qty ? count : qty;
    return List.generate(take, (i) => (start + i).toString().padLeft(8, '0'));
  }

  factory TransferRecord.fromJson(Map<String, dynamic> json) {
    final to = json['to_org'] ?? json['organizations'];
    final from = json['from_org'];
    return TransferRecord(
      id: json['id'] as String,
      fromOrgId: json['from_org_id'] as String,
      toOrgId: json['to_org_id'] as String,
      fromName: from is Map ? from['name'] as String? : json['from_name'] as String?,
      toName: to is Map ? to['name'] as String? : json['to_name'] as String?,
      toPlace: to is Map ? to['place'] as String? : json['to_place'] as String?,
      serialStart: json['serial_start'] as String,
      serialEnd: json['serial_end'] as String,
      qty: (json['qty'] as num).toInt(),
      status: TransferStatus.fromWire(json['status'] as String?),
      createdAt: DateTime.parse(json['created_at'] as String),
      shippedAt: json['shipped_at'] == null
          ? null
          : DateTime.parse(json['shipped_at'] as String),
      deliveredAt: json['delivered_at'] == null
          ? null
          : DateTime.parse(json['delivered_at'] as String),
    );
  }
}
