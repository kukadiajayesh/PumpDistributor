import 'app_user.dart';
import 'metrics.dart';
import 'organization.dart';

/// What tapping a profile row does. A row without one is display-only, and the
/// screen leaves its chevron off — the arrow is a promise of somewhere to go,
/// and every row used to carry one whether or not it led anywhere.
enum ProfileAction { yourName, companyDetails, changePassword }

class ProfileRow {
  const ProfileRow(this.name, this.value, {this.action});
  final String name;
  final String value;
  final ProfileAction? action;
}

/// What the profile screen shows for the signed-in account. Built from the
/// session and the loaded metrics rather than a static table, so the counts
/// ("12 dealers") are the real ones.
class ProfileView {
  const ProfileView({
    required this.initials,
    required this.name,
    required this.tag,
    required this.meta1,
    required this.meta2,
    required this.rows,
  });

  final String initials;
  final String name;
  final String tag;
  final String meta1;
  final String meta2;
  final List<ProfileRow> rows;

  /// Placeholder used before sign-in, when there is no account to describe.
  /// Nothing here is actionable, so it carries no rows at all.
  static const signedOut = ProfileView(
    initials: '—',
    name: 'Not signed in',
    tag: 'Guest',
    meta1: 'Sign in to see your account',
    meta2: '',
    rows: [],
  );

  factory ProfileView.from({
    AppUser? user,
    Organization? org,
    required DashboardMetrics metrics,
  }) {
    if (user == null) return signedOut;

    final orgName = org?.name ?? user.orgName;
    final initials = org?.badgeInitials ?? _initialsOf(orgName);

    final tag = switch (user.role) {
      OrgRole.admin => 'Admin · Head office',
      OrgRole.distributor => 'Distributor',
      OrgRole.dealer => 'Dealer',
    };

    // Shown blank rather than falling back to the org name the way
    // [AppUser.displayName] does — beside a Company details row carrying that
    // same name, the fallback read as though the person were called after
    // their own company.
    final personalName = user.fullName?.trim() ?? '';
    final nameRow = ProfileRow(
      'Your name',
      personalName.isEmpty ? 'Not set' : personalName,
      action: ProfileAction.yourName,
    );

    // Language and Help & support used to sit at the bottom of all three
    // lists. Neither had anything behind it, so both are gone rather than
    // left as chevrons that go nowhere.
    //
    // The admin's Distributors / Dealers / Stock in network rows have moved to
    // the dashboard: they describe the network, not the account.
    final rows = switch (user.role) {
      OrgRole.admin => [
        nameRow,
        ProfileRow(
          'Company details',
          orgName,
          action: ProfileAction.companyDetails,
        ),
        const ProfileRow('Warranty policy', '3 / 6 / 9 / 12 months'),
        const ProfileRow('Change password', '', action: ProfileAction.changePassword),
      ],
      // A distributor's and a dealer's own figures stay put — they have no
      // dashboard card of their own to move to.
      OrgRole.distributor => [
        nameRow,
        ProfileRow('Business details', user.orgId),
        ProfileRow('My dealers', '${metrics.dealerCount}'),
        ProfileRow('My stock', '${metrics.stockOnHand}'),
        const ProfileRow('Warranty policy', 'View only'),
        const ProfileRow('Change password', '', action: ProfileAction.changePassword),
      ],
      OrgRole.dealer => [
        nameRow,
        ProfileRow('Business details', user.orgId),
        ProfileRow('Stock on hand', '${metrics.stockOnHand}'),
        ProfileRow('Sales this month', '${metrics.salesThisMonth}'),
        const ProfileRow('Warranty policy', 'View only'),
        const ProfileRow('Change password', '', action: ProfileAction.changePassword),
      ],
    };

    return ProfileView(
      initials: initials,
      name: user.displayName,
      tag: tag,
      meta1: '${user.orgId} · ${user.email}',
      meta2: org?.place ?? '',
      rows: rows,
    );
  }

  static String _initialsOf(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return '?';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return (words[0].substring(0, 1) + words[1].substring(0, 1)).toUpperCase();
  }
}
