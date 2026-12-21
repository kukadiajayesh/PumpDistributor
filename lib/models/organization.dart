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
    this.email,
    this.gst,
    this.initials,
    this.parentId,
    this.hasPassword = false,
    this.hasDevice = true,
    this.avatarPath,
  });

  final String id;
  final OrgRole role;
  final String name;
  final String? place;
  final String? mobile;

  /// Where the set-password link is sent, and the address the org signs in
  /// with. Null for rows created before the column existed — those cannot be
  /// re-invited until one is filled in.
  final String? email;

  final String? gst;
  final String? initials;
  final String? parentId;

  /// Profile picture, as a path in the `app-uploads` bucket. Null shows the
  /// initials instead.
  final String? avatarPath;

  /// Whether the login behind this org has ever chosen a password, per
  /// `org_directory()`. Only that function knows this — a plain `organizations`
  /// row (as read by e.g. serial trace lookups) always defaults this to false,
  /// since nothing outside the manage sheet reads it.
  final bool hasPassword;

  /// Whether a phone is registered for push notifications for this org, per
  /// `org_directory()`. Assumed true when unknown, so nothing warns without
  /// evidence.
  final bool hasDevice;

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
  String get contactLine => [
    place,
    mobile,
  ].whereType<String>().where((e) => e.isNotEmpty).join(' · ');

  /// Id, role and parent are what the rest of the data references, so they are
  /// not parameters here. [name] is: nothing joins on it, so a rename is a
  /// display change rather than a structural one.
  ///
  /// Omitting an argument leaves that column alone. Passing an empty [gst]
  /// clears it, which is a real edit: GST is optional for dealers, so a number
  /// entered by mistake has to be removable. An empty [name] is ignored — an
  /// organization with no name renders as a blank row everywhere.
  ///
  /// [email] is deliberately *not* clearable the same way — it is the address
  /// the account signs in with, so an empty string leaves it untouched rather
  /// than orphaning the login.
  Organization copyWith({
    String? name,
    String? place,
    String? mobile,
    String? email,
    String? gst,
    String? avatarPath,
  }) {
    final trimmedGst = gst?.trim();
    final trimmedEmail = email?.trim();
    final trimmedName = name?.trim();
    final nextName = (trimmedName == null || trimmedName.isEmpty)
        ? this.name
        : trimmedName;
    return Organization(
      id: id,
      role: role,
      name: nextName,
      place: place?.trim() ?? this.place,
      mobile: mobile?.trim() ?? this.mobile,
      email: (trimmedEmail == null || trimmedEmail.isEmpty)
          ? this.email
          : trimmedEmail.toLowerCase(),
      gst: trimmedGst == null
          ? this.gst
          : (trimmedGst.isEmpty ? null : trimmedGst),
      // Dropped when the name changes so [badgeInitials] re-derives from the
      // new one — a renamed org keeping the old letters on its avatar is the
      // sort of thing nobody notices until it looks broken.
      initials: nextName == this.name ? initials : null,
      parentId: parentId,
      hasPassword: hasPassword,
      hasDevice: hasDevice,
      // An empty string removes the picture.
      avatarPath: avatarPath == null
          ? this.avatarPath
          : (avatarPath.isEmpty ? null : avatarPath),
    );
  }

  factory Organization.fromJson(Map<String, dynamic> json) => Organization(
    id: json['id'] as String,
    role: OrgRole.fromWire(json['type'] as String?),
    name: json['name'] as String,
    place: json['place'] as String?,
    mobile: json['mobile'] as String?,
    email: json['email'] as String?,
    gst: json['gst'] as String?,
    initials: json['initials'] as String?,
    parentId: json['parent_id'] as String?,
    hasPassword: json['has_password'] as bool? ?? false,
    hasDevice: json['has_device'] as bool? ?? true,
    avatarPath: json['avatar_path'] as String?,
  );
}

/// The outcome of onboarding an organization: the row that was created, plus
/// whether the generated password actually reached [email].
///
/// The plaintext password is never part of this — it is generated inside the
/// `invite-org` edge function, handed to GoTrue, mailed, and discarded. The app
/// only ever learns whether delivery succeeded, which is all the confirmation
/// screen needs and the least it can leak.
class OrgCreation {
  const OrgCreation({
    required this.org,
    required this.email,
    required this.inviteSent,
    this.note,
    this.simulated = false,
  });

  final Organization org;

  /// The address the credentials were sent to. Kept alongside [org] because a
  /// failed write should still be able to tell the user where it aimed.
  final String email;

  /// True only when the mail provider accepted the message. False means the
  /// account exists but nobody has been told its password — recoverable
  /// through the sign-in screen's Forgot-password flow.
  final bool inviteSent;

  /// Why [inviteSent] is false, in words the UI can show. Null when it is true.
  final String? note;

  /// The in-memory demo backend produced this; nothing left the device.
  final bool simulated;
}

/// Outcome of changing an organization's email.
class OrgEmailUpdate {
  const OrgEmailUpdate({
    required this.email,
    required this.linkSent,
    this.note,
  });

  final String email;

  /// A fresh set-password link was handed to the mail provider.
  final bool linkSent;
  final String? note;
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
  String get email => org.email ?? '';
  String get initials => org.badgeInitials;
  String? get avatarPath => org.avatarPath;

  factory OrgSummary.fromJson(Map<String, dynamic> json) => OrgSummary(
    org: Organization.fromJson(json),
    stockCount: (json['stock_count'] as num?)?.toInt() ?? 0,
    soldCount: (json['sold_count'] as num?)?.toInt() ?? 0,
    dealerCount: (json['dealer_count'] as num?)?.toInt() ?? 0,
  );
}

/// Everything that still points at an organization. An org may only be deleted
/// once every count is zero — a record referenced by a sale or a transfer is
/// part of the audit trail, and removing it would leave those rows naming an
/// organization that no longer exists.
class OrgUsage {
  const OrgUsage({
    this.stock = 0,
    this.sales = 0,
    this.transfers = 0,
    this.returns = 0,
    this.dealers = 0,
  });

  /// Units the organization physically holds — in stock, or swapped out and
  /// not yet cleared. Sold units are counted by [sales] instead, so a unit is
  /// never counted twice.
  final int stock;

  /// Sales it recorded.
  final int sales;

  /// Transfers naming it as sender or receiver.
  final int transfers;

  /// Warranty claims it raised.
  final int returns;

  /// Dealers underneath it — only ever non-zero for a distributor.
  final int dealers;

  bool get isEmpty =>
      stock == 0 &&
      sales == 0 &&
      transfers == 0 &&
      returns == 0 &&
      dealers == 0;

  bool get isNotEmpty => !isEmpty;

  /// The non-zero counts, phrased for the delete-blocked message. Order runs
  /// from the most actionable (move the stock on) to the least (history that
  /// will never clear).
  List<String> get blockers => [
    if (stock > 0) '$stock ${stock == 1 ? 'unit' : 'units'} on hand',
    if (dealers > 0)
      '$dealers ${dealers == 1 ? 'dealer' : 'dealers'} underneath',
    if (sales > 0) '$sales ${sales == 1 ? 'sale' : 'sales'} on record',
    if (transfers > 0)
      '$transfers ${transfers == 1 ? 'transfer' : 'transfers'} on record',
    if (returns > 0)
      '$returns ${returns == 1 ? 'warranty claim' : 'warranty claims'}',
  ];

  factory OrgUsage.fromJson(Map<String, dynamic> json) => OrgUsage(
    stock: (json['stock_count'] as num?)?.toInt() ?? 0,
    sales: (json['sales_count'] as num?)?.toInt() ?? 0,
    transfers: (json['transfer_count'] as num?)?.toInt() ?? 0,
    returns: (json['return_count'] as num?)?.toInt() ?? 0,
    dealers: (json['dealer_count'] as num?)?.toInt() ?? 0,
  );
}
