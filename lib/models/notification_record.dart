import '../util/dates.dart';

/// One row in the notifications list. `kind` is a colour key the screen maps
/// to a dot colour — the palette stays in the theme, not in the database.
class NotificationRecord {
  const NotificationRecord({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.kind,
    this.readAt,
    this.link,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final String? kind;
  final DateTime? readAt;

  /// Role-neutral key of the screen this notification is about ('incoming',
  /// 'faulty', 'returns', 'sales'); null opens nothing.
  final String? link;

  String get whenLabel => relativeLabel(createdAt);
  bool get isUnread => readAt == null;

  NotificationRecord markRead(DateTime when) => NotificationRecord(
    id: id,
    title: title,
    body: body,
    createdAt: createdAt,
    kind: kind,
    readAt: readAt ?? when,
    link: link,
  );

  factory NotificationRecord.fromJson(Map<String, dynamic> json) =>
      NotificationRecord(
        id: json['id'].toString(),
        title: json['title'] as String,
        body: json['body'] as String? ?? '',
        createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
        kind: json['kind'] as String?,
        readAt: json['read_at'] == null
            ? null
            : DateTime.parse(json['read_at'] as String).toLocal(),
        link: json['link'] as String?,
      );
}
