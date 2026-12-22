const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `Jul 12, 2026` — the long form used on sale and warranty screens.
String formatLongDate(DateTime d) =>
    '${_months[d.month - 1]} ${d.day}, ${d.year}';

/// `Jul 12, 2026 · 6:05 PM` — a date with its time of day, in local time.
String formatDateTime(DateTime d) {
  final local = d.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour < 12 ? 'AM' : 'PM';
  return '${formatLongDate(local)} · $hour:$minute $suffix';
}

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
  // Past a day, count calendar days rather than 24-hour blocks: 09:00 two
  // days ago is not "Yesterday" just because fewer than 48 hours have passed.
  final days = -daysUntil(when, now: reference);
  if (days <= 1) return 'Yesterday';
  if (days < 14) return '$days days ago';
  return formatShortDate(when);
}

/// Whole days from now until [when]; negative once it has passed.
int daysUntil(DateTime when, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  // UTC dates so a daylight-saving change between the two (a 23- or 25-hour
  // "day") can't knock the count off by one.
  final from = DateTime.utc(reference.year, reference.month, reference.day);
  final to = DateTime.utc(when.year, when.month, when.day);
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
