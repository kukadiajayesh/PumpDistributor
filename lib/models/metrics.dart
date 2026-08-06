/// One column of the reports bar chart.
class MonthlySales {
  const MonthlySales({
    required this.month,
    required this.value,
    this.isCurrent = false,
  });

  /// Short month label, e.g. `Jul`.
  final String month;
  final int value;

  /// The month in progress, drawn highlighted.
  final bool isCurrent;

  /// Bar height as a percentage of the tallest column in the series.
  static int heightPct(MonthlySales point, Iterable<MonthlySales> series) {
    final peak = series.fold<int>(0, (max, p) => p.value > max ? p.value : max);
    if (peak == 0) return 0;
    // Floor at 2% so a non-zero month is still visible as a sliver.
    final pct = (point.value / peak * 100).round();
    return point.value > 0 && pct < 2 ? 2 : pct;
  }

  factory MonthlySales.fromJson(Map<String, dynamic> json) => MonthlySales(
    month: json['month'] as String,
    value: (json['value'] as num?)?.toInt() ?? 0,
    isCurrent: json['is_current'] as bool? ?? false,
  );
}

/// Headline numbers for the three dashboards. One shape covers all of them —
/// each role reads the fields that apply to it, and the repository only
/// computes what that role can see.
class DashboardMetrics {
  const DashboardMetrics({
    this.salesThisMonth = 0,
    this.salesLastMonth = 0,
    this.stockOnHand = 0,
    this.networkStock = 0,
    this.pendingReturns = 0,
    this.pendingReturnDealers = 0,
    this.oldestReturnDays,
    this.incomingCount = 0,
    this.incomingUnits = 0,
    this.dealerCount = 0,
    this.distributorCount = 0,
    this.stockRangeCount = 0,
  });

  /// All zeroes — what the dashboards show before the first load lands.
  const DashboardMetrics.empty() : this();

  final int salesThisMonth;
  final int salesLastMonth;

  /// Sellable units held by the caller's own organization.
  final int stockOnHand;

  /// Units held below the caller: the whole network for admin, the dealers'
  /// holdings for a distributor.
  final int networkStock;

  final int pendingReturns;
  final int pendingReturnDealers;
  final int? oldestReturnDays;

  /// Transfers addressed to the caller that are shipped but unconfirmed.
  final int incomingCount;
  final int incomingUnits;

  final int dealerCount;
  final int distributorCount;
  final int stockRangeCount;

  /// `▲ 12% vs last month`, or an absolute delta when the base is small.
  /// Returns an empty string when there is nothing to compare against.
  String get salesDeltaLabel {
    if (salesLastMonth == 0) {
      return salesThisMonth == 0 ? 'no sales yet' : 'first month of sales';
    }
    final diff = salesThisMonth - salesLastMonth;
    final arrow = diff >= 0 ? '▲' : '▼';
    // Percentages are noisy on small numbers, so show the unit change instead.
    if (salesLastMonth < 20) {
      return '$arrow ${diff.abs()} vs last month';
    }
    final pct = (diff.abs() / salesLastMonth * 100).round();
    return '$arrow $pct% vs last month';
  }

  /// `from 4 dealers · oldest 6 days`
  String get returnsSummary {
    final parts = <String>[];
    if (pendingReturnDealers > 0) {
      parts.add(
        'from $pendingReturnDealers dealer${pendingReturnDealers == 1 ? '' : 's'}',
      );
    }
    if (oldestReturnDays != null) {
      parts.add('oldest $oldestReturnDays day${oldestReturnDays == 1 ? '' : 's'}');
    }
    return parts.isEmpty ? 'nothing waiting on you' : parts.join(' · ');
  }

  /// `250 units in transit from Admin`
  String get incomingSummary => incomingUnits == 0
      ? 'nothing in transit'
      : '$incomingUnits units in transit from Admin';
}
