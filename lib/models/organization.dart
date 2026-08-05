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
