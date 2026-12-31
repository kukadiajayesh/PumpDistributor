/// A product type (pump model) from the `pump_models` catalogue. Every serial
/// range in a sale carries one, and replacements must match the type of the
/// faulty units they replace.
class ProductType {
  const ProductType({
    required this.code,
    required this.label,
    this.hp,
    this.stages,
  });

  final String code;
  final String label;
  final double? hp;
  final int? stages;

  /// `1.5 HP · 12 stage`, or empty when neither is recorded.
  String get specLabel => [
    if (hp != null) '${_trim(hp!)} HP',
    if (stages != null) '$stages stage',
  ].join(' · ');

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  factory ProductType.fromJson(Map<String, dynamic> json) => ProductType(
    code: json['code'] as String,
    label: json['label'] as String,
    hp: (json['hp'] as num?)?.toDouble(),
    stages: (json['stages'] as num?)?.toInt(),
  );
}

/// One serial range on a sale form, before it is submitted.
class TransferRangeInput {
  const TransferRangeInput({
    required this.start,
    required this.end,
    required this.modelCode,
    this.replacement = false,
    this.replacesModel,
  });

  final String start;
  final String end;
  final String modelCode;

  /// Sent to replace faulty units the receiver returned.
  final bool replacement;

  /// Product type of the faulty units this range clears ('' when they never
  /// had one recorded). Only meaningful when [replacement] is true.
  final String? replacesModel;

  int get count {
    final s = int.tryParse(start), e = int.tryParse(end);
    if (s == null || e == null || e < s) return 0;
    return e - s + 1;
  }

  Map<String, dynamic> toJson() => {
    'start': start,
    'end': end,
    'model_code': modelCode,
    'replacement': replacement,
    if (replacement) 'replaces_model': replacesModel ?? '',
  };
}

/// Faulty units an organization returned to the caller, and how many of them
/// the caller still has to replace — one row per sender and product type.
class FaultyOwed {
  const FaultyOwed({
    required this.orgId,
    required this.orgName,
    required this.received,
    required this.replaced,
    required this.owed,
    this.modelCode,
    this.modelLabel,
  });

  final String orgId;
  final String orgName;

  /// Null when the faulty units never had a product type recorded.
  final String? modelCode;
  final String? modelLabel;
  final int received;
  final int replaced;
  final int owed;

  String get typeLabel => modelLabel ?? 'Unspecified type';

  factory FaultyOwed.fromJson(Map<String, dynamic> json) => FaultyOwed(
    orgId: json['org_id'] as String,
    orgName: json['org_name'] as String? ?? json['org_id'] as String,
    modelCode: json['model_code'] as String?,
    modelLabel: json['model_label'] as String?,
    received: (json['received'] as num?)?.toInt() ?? 0,
    replaced: (json['replaced'] as num?)?.toInt() ?? 0,
    owed: (json['owed'] as num?)?.toInt() ?? 0,
  );
}

/// A dealer's view of its own warranty swaps for one product type: faulty
/// units it swapped out of its stock, the replacements its distributor has
/// sent back, and the shortfall still to ask for.
class FaultyPending {
  const FaultyPending({
    required this.swapped,
    required this.received,
    required this.pending,
    this.modelCode,
    this.modelLabel,
  });

  final String? modelCode;
  final String? modelLabel;
  final int swapped;
  final int received;
  final int pending;

  String get typeLabel => modelLabel ?? 'Unspecified type';

  factory FaultyPending.fromJson(Map<String, dynamic> json) => FaultyPending(
    modelCode: json['model_code'] as String?,
    modelLabel: json['model_label'] as String?,
    swapped: (json['swapped'] as num?)?.toInt() ?? 0,
    received: (json['received'] as num?)?.toInt() ?? 0,
    pending: (json['pending'] as num?)?.toInt() ?? 0,
  );
}

/// Replacement units Admin has sent a distributor, per product type, and how
/// many of them the distributor can still pass on to its dealers.
class ReplacementsReady {
  const ReplacementsReady({
    required this.received,
    required this.sent,
    required this.available,
    this.modelCode,
    this.modelLabel,
  });

  final String? modelCode;
  final String? modelLabel;
  final int received;
  final int sent;
  final int available;

  String get typeLabel => modelLabel ?? 'Unspecified type';

  factory ReplacementsReady.fromJson(Map<String, dynamic> json) =>
      ReplacementsReady(
        modelCode: json['model_code'] as String?,
        modelLabel: json['model_label'] as String?,
        received: (json['received'] as num?)?.toInt() ?? 0,
        sent: (json['sent'] as num?)?.toInt() ?? 0,
        available: (json['available'] as num?)?.toInt() ?? 0,
      );
}

/// One replacement unit Admin sent a distributor that is still in its stock,
/// so it can be picked for a dealer.
class ReplacementUnit {
  const ReplacementUnit({
    required this.serial,
    this.modelCode,
    this.replacesModel = '',
  });

  final String serial;
  final String? modelCode;

  /// Product type of the faulty units it was sent for ('' when they never had
  /// one recorded).
  final String replacesModel;
}
