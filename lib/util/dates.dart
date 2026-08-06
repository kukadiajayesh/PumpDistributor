const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `Jul 12, 2026` — the long form used on sale and warranty screens.
String formatLongDate(DateTime d) =>
    '${_months[d.month - 1]} ${d.day}, ${d.year}';

/// `Jul 12` — the short form used in list rows and transfer tables.
String formatShortDate(DateTime d) => '${_months[d.month - 1]} ${d.day}';

/// `6 days ago` / `Yesterday` / `2 hours ago` — the age labels on returns and
/// notification rows.
String relativeLabel(DateTime when, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final diff = reference.difference(when);

  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) {
    final m = diff.inMinutes;
    return '$m minute${m == 1 ? '' : 's'} ago';
  }
  if (diff.inHours < 24) {
    final h = diff.inHours;
    return '$h hour${h == 1 ? '' : 's'} ago';
  }
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 14) return '${diff.inDays} days ago';
  return formatShortDate(when);
}

/// Whole days from now until [when]; negative once it has passed.
int daysUntil(DateTime when, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final from = DateTime(reference.year, reference.month, reference.day);
  final to = DateTime(when.year, when.month, when.day);
  return to.difference(from).inDays;
}

/// Warranty expiry for a sale made on [from] with an [months]-month term.
/// Clamps the day when the target month is shorter (Aug 31 + 6 → Feb 28/29).
DateTime addMonths(DateTime from, int months) {
  final totalMonths = from.month - 1 + months;
  final year = from.year + totalMonths ~/ 12;
  final month = totalMonths % 12 + 1;
  final lastDayOfMonth = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, from.day.clamp(1, lastDayOfMonth));
}
