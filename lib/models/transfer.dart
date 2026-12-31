import '../util/dates.dart';

/// A movement of a serial range between two organizations. Recorded already
/// complete — there is no separate shipped/delivered stopover to track,
/// since ownership moves in the same step the transfer is created.
class TransferRecord {
  const TransferRecord({
    required this.id,
    required this.fromOrgId,
    required this.toOrgId,
    required this.serialStart,
    required this.serialEnd,
    required this.qty,
    required this.createdAt,
    this.fromName,
    this.toName,
    this.toPlace,
    this.toMobile,
    this.toGst,
    this.invoicePath,
    this.invoiceMeta,
    this.modelCode,
    this.modelLabel,
    this.batchId,
    this.isReplacement = false,
  });

  final String id;
  final String fromOrgId;
  final String toOrgId;
  final String? fromName;
  final String? toName;
  final String? toPlace;
  final String? toMobile;
  final String? toGst;
  final String serialStart;
  final String serialEnd;
  final int qty;
  final DateTime createdAt;
  final String? invoicePath;
  final String? invoiceMeta;

  /// Product type of every serial in this range.
  final String? modelCode;
  final String? modelLabel;

  /// Shared by every range sent in one submission.
  final String? batchId;

  /// Sent to replace faulty units the receiver returned.
  final bool isReplacement;

  /// Both ends, or the one serial when that is all there is. Replacements are
  /// single units, so ones saved together are listed rather than shown as a
  /// range.
  String get rangeLabel {
    if (serialStart == serialEnd) return serialStart;
    if (!isReplacement) return '$serialStart – $serialEnd';
    const most = 5;
    final more = qty > most ? ' + ${qty - most} more' : '';
    return '${sampleSerials(most).join(', ')}$more';
  }

  String get dateLabel => formatShortDate(createdAt);

  /// First [count] serials in the range, for the serial-chip previews.
  List<String> sampleSerials([int count = 12]) {
    final start = int.tryParse(serialStart);
    if (start == null) return const [];
    final take = count < qty ? count : qty;
    return List.generate(take, (i) => (start + i).toString().padLeft(8, '0'));
  }

  /// Every serial in the range, in order.
  List<String> allSerials() => sampleSerials(qty);

  factory TransferRecord.fromJson(Map<String, dynamic> json) {
    final to = json['to_org'] ?? json['organizations'];
    final from = json['from_org'];
    return TransferRecord(
      id: json['id'] as String,
      fromOrgId: json['from_org_id'] as String,
      toOrgId: json['to_org_id'] as String,
      fromName: from is Map
          ? from['name'] as String?
          : json['from_name'] as String?,
      toName: to is Map ? to['name'] as String? : json['to_name'] as String?,
      toPlace: to is Map ? to['place'] as String? : json['to_place'] as String?,
      toMobile: to is Map
          ? to['mobile'] as String?
          : json['to_mobile'] as String?,
      toGst: to is Map ? to['gst'] as String? : json['to_gst'] as String?,
      serialStart: json['serial_start'] as String,
      serialEnd: json['serial_end'] as String,
      qty: (json['qty'] as num).toInt(),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      invoicePath: json['invoice_path'] as String?,
      invoiceMeta: json['invoice_meta'] as String?,
      modelCode: json['model_code'] as String?,
      modelLabel: json['pump_models'] is Map
          ? (json['pump_models'] as Map)['label'] as String?
          : json['model_label'] as String?,
      batchId: json['batch_id'] as String?,
      isReplacement: json['is_replacement'] as bool? ?? false,
    );
  }
}
