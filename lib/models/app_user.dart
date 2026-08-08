import 'organization.dart';

/// The signed-in user, joined with the organization they act for. Produced by
/// `AuthService.signIn` from `auth.users` + `profiles` + `organizations`.
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.orgId,
    required this.orgName,
    required this.role,
    this.fullName,
  });

  final String id;
  final String email;
  final String orgId;
  final String orgName;
  final OrgRole role;
  final String? fullName;

  /// Screen id this user lands on after signing in — mirrors the routing the
  /// prototype did by inspecting the email prefix.
  String get homeScreen => switch (role) {
    OrgRole.admin => 'aDash',
    OrgRole.distributor => 'dDash',
    OrgRole.dealer => 'lDash',
  };

  String get displayName => fullName?.isNotEmpty == true ? fullName! : orgName;

  AppUser copyWith({String? orgName, String? fullName}) => AppUser(
    id: id,
    email: email,
    orgId: orgId,
    orgName: orgName ?? this.orgName,
    role: role,
    fullName: fullName ?? this.fullName,
  );
}
