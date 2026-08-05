const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `Jul 12, 2026` — the long form used on sale and warranty screens.
String formatLongDate(DateTime d) =>
    '${_months[d.month - 1]} ${d.day}, ${d.year}';

/// `Jul 12` — the short form used in list rows and transfer tables.
String formatShortDate(DateTime d) => '${_months[d.month - 1]} ${d.day}';

/// Warranty expiry for a sale made on [from] with an [months]-month term.
/// Clamps the day when the target month is shorter (Aug 31 + 6 → Feb 28/29).
DateTime addMonths(DateTime from, int months) {
  final totalMonths = from.month - 1 + months;
  final year = from.year + totalMonths ~/ 12;
  final month = totalMonths % 12 + 1;
  final lastDayOfMonth = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, from.day.clamp(1, lastDayOfMonth));
}
