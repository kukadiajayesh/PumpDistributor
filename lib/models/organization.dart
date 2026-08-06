/// Role of an organization in the warranty chain. String values match the
/// Postgres `org_type` enum in supabase/schema.sql.
enum OrgRole {
  admin('admin'),
  distributor('distributor'),
  dealer('dealer');

  const OrgRole(this.wire);
  final String wire;

  static OrgRole fromWire(String? value) => switch (value) {
    'admin' => OrgRole.admin,
    'distributor' => OrgRole.distributor,
    'dealer' => OrgRole.dealer,
    _ => OrgRole.dealer,
  };

  /// The short role key the existing UI uses for tab bars and profiles
  /// (`AppState.role`), which predates this enum.
  String get uiKey => switch (this) {
    OrgRole.admin => 'admin',
    OrgRole.distributor => 'dist',
    OrgRole.dealer => 'dealer',
  };
}

/// A manufacturer, distributor or dealer. `id` is the human-facing code the
/// screens already display (ADM-001, DST-014, DLR-108).
class Organization {
  const Organization({
    required this.id,
    required this.role,
    required this.name,
    this.place,
    this.mobile,
    this.gst,
    this.initials,
    this.parentId,
  });

  final String id;
  final OrgRole role;
  final String name;
  final String? place;
  final String? mobile;
  final String? gst;
  final String? initials;
  final String? parentId;

  /// Falls back to the first letters of the name when the column is empty, so
  /// avatars never render blank for records created through the app.
  String get badgeInitials {
    final stored = initials;
    if (stored != null && stored.isNotEmpty) return stored;
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return '?';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return (words[0].substring(0, 1) + words[1].substring(0, 1)).toUpperCase();
  }

  /// `Nashik, MH · 99000 14014`
  String get contactLine =>
      [place, mobile].whereType<String>().where((e) => e.isNotEmpty).join(' · ');

  factory Organization.fromJson(Map<String, dynamic> json) => Organization(
    id: json['id'] as String,
    role: OrgRole.fromWire(json['type'] as String?),
    name: json['name'] as String,
    place: json['place'] as String?,
    mobile: json['mobile'] as String?,
    gst: json['gst'] as String?,
    initials: json['initials'] as String?,
    parentId: json['parent_id'] as String?,
  );
}

/// An organization plus the counts the directory and detail screens show.
/// Computed server-side by the `org_directory` function so the client never
/// has to page through serials to count them.
class OrgSummary {
  const OrgSummary({
    required this.org,
    this.stockCount = 0,
    this.soldCount = 0,
    this.dealerCount = 0,
  });

  final Organization org;

  /// Sellable units this organization holds.
  final int stockCount;

  /// Units sold by it (dealers) or by its dealers (distributors).
  final int soldCount;

  /// Dealers underneath it — only meaningful for a distributor.
  final int dealerCount;

  String get id => org.id;
  String get name => org.name;
  String get place => org.place ?? '';
  String get mobile => org.mobile ?? '';
  String get initials => org.badgeInitials;

  factory OrgSummary.fromJson(Map<String, dynamic> json) => OrgSummary(
    org: Organization.fromJson(json),
    stockCount: (json['stock_count'] as num?)?.toInt() ?? 0,
    soldCount: (json['sold_count'] as num?)?.toInt() ?? 0,
    dealerCount: (json['dealer_count'] as num?)?.toInt() ?? 0,
  );
}
