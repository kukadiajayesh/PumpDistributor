import '../util/dates.dart';

/// A contiguous block of serials an organization holds, as the humans think of
/// it ("Received Jul 28 · TRF-D-0881 · 06260101 – 06260146").
class StockRange {
  const StockRange({
    required this.start,
    required this.end,
    required this.count,
    this.transferId,
    this.receivedOn,
    this.fromName,
  });

  final String start;
  final String end;
  final int count;
  final String? transferId;
  final DateTime? receivedOn;

  /// Name of the org that sent this block, when it arrived via a transfer.
  final String? fromName;

  /// Both ends, or the one serial when that is all there is.
  String get rangeLabel => start == end ? start : '$start – $end';

  /// Every serial in the block, in order.
  List<String> get serials => [
    if (int.tryParse(start) case final first?)
      for (var i = 0; i < count; i++) (first + i).toString().padLeft(8, '0'),
  ];

  /// `Received Jul 28 · Krishna Agri Distributors`, falling back to the
  /// transfer id when the sender's name isn't known, and gracefully when
  /// either half is missing.
  String get sourceLabel {
    final received = receivedOn == null
        ? null
        : 'Received ${formatShortDate(receivedOn!)}';
    return [received, fromName ?? transferId].whereType<String>().join(' · ');
  }
}

/// How many units of one product type an organization holds.
class StockByModel {
  const StockByModel({
    required this.code,
    required this.label,
    required this.count,
    this.serials = const [],
  });

  final String code;
  final String label;
  final int count;

  /// A first page of this type's serials, for the pick-from-stock chips.
  final List<String> serials;
}

/// What an organization currently holds — the backing data for the stock
/// screens and the serial chips on sell step 1.
class StockSnapshot {
  const StockSnapshot({
    required this.total,
    required this.ranges,
    required this.serials,
    this.byModel = const [],
  });

  const StockSnapshot.empty()
    : total = 0,
      ranges = const [],
      serials = const [],
      byModel = const [];

  /// On-hand units per product type, largest first.
  final List<StockByModel> byModel;

  /// Number of sellable serials on hand.
  final int total;

  /// Contiguous blocks, newest first.
  final List<StockRange> ranges;

  /// The first page of individual serials, for the pick-from-stock chips.
  final List<String> serials;

  bool get isEmpty => total == 0;

  /// How many serials exist beyond the ones in [serials] — drives the
  /// "+ 38 more serials" line.
  int get remaining => total - serials.length < 0 ? 0 : total - serials.length;

  /// Groups a sorted list of serials into contiguous runs.
  static List<StockRange> groupIntoRanges(
    List<String> sorted, {
    String? transferId,
    DateTime? receivedOn,
    String? fromName,
  }) {
    if (sorted.isEmpty) return const [];
    final ranges = <StockRange>[];
    var start = sorted.first;
    var previous = sorted.first;

    for (final serial in sorted.skip(1)) {
      final isConsecutive =
          (int.tryParse(serial) ?? -1) == (int.tryParse(previous) ?? -2) + 1;
      if (!isConsecutive) {
        ranges.add(
          _range(
            start,
            previous,
            transferId: transferId,
            receivedOn: receivedOn,
            fromName: fromName,
          ),
        );
        start = serial;
      }
      previous = serial;
    }
    ranges.add(
      _range(
        start,
        previous,
        transferId: transferId,
        receivedOn: receivedOn,
        fromName: fromName,
      ),
    );
    return ranges;
  }

  static StockRange _range(
    String start,
    String end, {
    String? transferId,
    DateTime? receivedOn,
    String? fromName,
  }) => StockRange(
    start: start,
    end: end,
    count: (int.parse(end) - int.parse(start)) + 1,
    transferId: transferId,
    receivedOn: receivedOn,
    fromName: fromName,
  );
}
