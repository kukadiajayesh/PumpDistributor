import 'app_user.dart';
import 'metrics.dart';
import 'organization.dart';

class ProfileRow {
  const ProfileRow(this.name, this.value);
  final String name;
  final String value;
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
  static const signedOut = ProfileView(
    initials: '—',
    name: 'Not signed in',
    tag: 'Guest',
    meta1: 'Sign in to see your account',
    meta2: '',
    rows: [ProfileRow('Language', 'English'), ProfileRow('Help & support', '')],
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

    final rows = switch (user.role) {
      OrgRole.admin => [
        ProfileRow('Company details', orgName),
        ProfileRow('Distributors', '${metrics.distributorCount}'),
        ProfileRow('Dealers', '${metrics.dealerCount}'),
        ProfileRow('Stock in network', '${metrics.networkStock}'),
        const ProfileRow('Warranty policy', '3 / 6 / 9 / 12 months'),
        const ProfileRow('Change password', ''),
        const ProfileRow('Language', 'English'),
        const ProfileRow('Help & support', ''),
      ],
      OrgRole.distributor => [
        ProfileRow('Business details', user.orgId),
        ProfileRow('My dealers', '${metrics.dealerCount}'),
        ProfileRow('My stock', '${metrics.stockOnHand}'),
        const ProfileRow('Warranty policy', 'View only'),
        const ProfileRow('Change password', ''),
        const ProfileRow('Language', 'English'),
        const ProfileRow('Help & support', ''),
      ],
      OrgRole.dealer => [
        ProfileRow('Business details', user.orgId),
        ProfileRow('Stock on hand', '${metrics.stockOnHand}'),
        ProfileRow('Sales this month', '${metrics.salesThisMonth}'),
        const ProfileRow('Warranty policy', 'View only'),
        const ProfileRow('Change password', ''),
        const ProfileRow('Language', 'English'),
        const ProfileRow('Help & support', ''),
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
