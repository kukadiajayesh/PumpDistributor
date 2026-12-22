import '../util/dates.dart';
import 'pump.dart';
import 'sale_record.dart';

/// One hop in a serial's chain of custody.
class TraceStep {
  const TraceStep({required this.stage, required this.who, this.occurredOn});

  final String stage;
  final String who;
  final DateTime? occurredOn;

  String get whenLabel =>
      occurredOn == null ? '—' : formatLongDate(occurredOn!);
}

/// Everything the lookup screens need about one serial: where it has been,
/// whether it was sold, and whether the warranty is still live.
class SerialTrace {
  const SerialTrace({
    required this.serial,
    required this.exists,
    this.pump,
    this.sale,
    this.steps = const [],
    this.replacedBy,
    this.replacedOn,
    this.replacedFrom,
    this.replacedFromOn,
  });

  const SerialTrace.notFound(this.serial)
    : exists = false,
      pump = null,
      sale = null,
      steps = const [],
      replacedBy = null,
      replacedOn = null,
      replacedFrom = null,
      replacedFromOn = null;

  final String serial;
  final bool exists;
  final Pump? pump;
  final SaleRecord? sale;
  final List<TraceStep> steps;

  /// This unit was swapped out under warranty for [replacedBy].
  final String? replacedBy;
  final DateTime? replacedOn;

  /// This unit is the replacement that took over from [replacedFrom].
  final String? replacedFrom;
  final DateTime? replacedFromOn;

  /// Already swapped out — it cannot be replaced again; the warranty now lives
  /// on [replacedBy].
  bool get isReplaced =>
      replacedBy != null || pump?.status == PumpStatus.replaced;

  /// Is itself a replacement unit.
  bool get isReplacement => replacedFrom != null;

  bool get isSold => sale != null;

  bool get warrantyActive {
    final end = sale?.warrantyEnd;
    return end != null && daysUntil(end) >= 0;
  }

  int get daysRemaining {
    final end = sale?.warrantyEnd;
    if (end == null) return 0;
    final days = daysUntil(end);
    return days < 0 ? 0 : days;
  }

  /// `12 months · ends Jul 12, 2027`
  String get coverLabel => sale == null
      ? '—'
      : '${sale!.warrantyMonths} months · '
            '${warrantyActive ? 'ends' : 'ended'} ${sale!.warrantyEndLabel}';

  /// Whether [orgId] is the dealer that sold it — the dealer warranty check
  /// treats another shop's sale as "not covered here".
  bool soldBy(String orgId) => sale?.dealerOrgId == orgId;
}
