import 'sale_record.dart';

/// Lifecycle of one serial. Values match the Postgres `pump_status` enum.
enum PumpStatus {
  inStock('in_stock'),
  sold('sold'),
  returned('returned'),
  replaced('replaced');

  const PumpStatus(this.wire);
  final String wire;

  static PumpStatus fromWire(String? value) => switch (value) {
    'sold' => PumpStatus.sold,
    'returned' => PumpStatus.returned,
    'replaced' => PumpStatus.replaced,
    _ => PumpStatus.inStock,
  };
}

/// One physical pump.
class Pump {
  const Pump({
    required this.serial,
    required this.ownerOrgId,
    required this.status,
    this.modelLabel,
    this.batch,
    this.receivedOn,
  });

  final String serial;
  final String ownerOrgId;
  final PumpStatus status;
  final String? modelLabel;
  final String? batch;
  final DateTime? receivedOn;

  factory Pump.fromJson(Map<String, dynamic> json) => Pump(
    serial: json['serial'] as String,
    ownerOrgId: json['owner_org_id'] as String,
    status: PumpStatus.fromWire(json['status'] as String?),
    modelLabel: json['pump_models'] is Map
        ? (json['pump_models'] as Map)['label'] as String?
        : json['model_label'] as String?,
    batch: json['batch'] as String?,
    receivedOn: json['received_on'] == null
        ? null
        : DateTime.parse(json['received_on'] as String),
  );
}

/// A serial in a picker list, with the one-line note the radio tiles show —
/// either "V4 · 1.5 HP · 12 stage · same model" for replacement candidates or
/// "Swapped Jul 31 · warranty to Mar 14, 2027" for damaged units on hand.
class HeldUnit {
  const HeldUnit({
    required this.serial,
    required this.note,
    this.escalated = false,
  });

  final String serial;
  final String note;

  /// True when an escalation already exists for this unit.
  final bool escalated;
}

/// Why a serial can or cannot be sold. Drives the three states the sell-step-1
/// screen renders: green "in your stock" panel, red already-sold banner, red
/// not-your-stock banner.
enum SerialVerdict { sellable, alreadySold, notYours, unknown }

/// Result of checking a serial before a sale.
class SerialCheck {
  const SerialCheck({
    required this.serial,
    required this.verdict,
    this.pump,
    this.sale,
  });

  const SerialCheck.unknown(this.serial)
    : verdict = SerialVerdict.unknown,
      pump = null,
      sale = null;

  final String serial;
  final SerialVerdict verdict;
  final Pump? pump;

  /// Populated when [verdict] is [SerialVerdict.alreadySold].
  final SaleRecord? sale;

  bool get sellable => verdict == SerialVerdict.sellable;

  /// Message shown under the serial field when the serial cannot be sold.
  /// Mirrors the copy the prototype hard-coded for serial 06260014.
  String get problemMessage => switch (verdict) {
    SerialVerdict.alreadySold =>
      sale == null
          ? 'This pump has already been sold. Use warranty check instead.'
          : 'Already sold on ${sale!.soldOnLabel} to ${sale!.farmerName}. '
                'Use warranty check instead.',
    SerialVerdict.notYours || SerialVerdict.unknown =>
      'This serial is not in your stock. Check the nameplate, or ask your '
          'distributor to transfer it.',
    SerialVerdict.sellable => '',
  };
}
