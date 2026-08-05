import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../models/app_user.dart';
import '../models/organization.dart';
import '../repositories/in_memory_pump_repository.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Sign-in, sign-out and the identity of the current user.
///
/// The screens only ever see an [AppUser], which already carries the
/// organization the user acts for — that org id is what every repository call
/// is scoped by.
abstract class AuthService {
  AppUser? get currentUser;

  Future<AppUser> signIn({required String email, required String password});

  Future<void> signOut();

  Future<void> sendPasswordReset(String email);
}

/// Offline stand-in used when no Supabase project is configured.
///
/// Deliberately keeps the prototype's rule — any email, password `pump1234`,
/// role taken from the email prefix — so the demo buttons and the existing
/// widget tests behave exactly as before.
class InMemoryAuthService implements AuthService {
  static const demoPassword = 'pump1234';

  AppUser? _current;

  @override
  AppUser? get currentUser => _current;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    if (password != demoPassword) {
      throw const AuthFailure(
        'That email and password don’t match. Check your password or reset it below.',
      );
    }

    final normalized = email.trim().toLowerCase();
    final role = normalized.startsWith('admin')
        ? OrgRole.admin
        : normalized.startsWith('dist')
        ? OrgRole.distributor
        : OrgRole.dealer;

    _current = AppUser(
      id: 'demo-${role.wire}',
      email: normalized,
      orgId: switch (role) {
        OrgRole.admin => DemoOrgs.admin,
        OrgRole.distributor => DemoOrgs.distributor,
        OrgRole.dealer => DemoOrgs.dealer,
      },
      orgName: switch (role) {
        OrgRole.admin => 'Sai Pumps Manufacturing',
        OrgRole.distributor => 'Krishna Agri Distributors',
        OrgRole.dealer => 'Sai Pump Center',
      },
      role: role,
    );
    return _current!;
  }

  @override
  Future<void> signOut() async => _current = null;

  @override
  Future<void> sendPasswordReset(String email) async {
    // Nothing to send without a backend; the UI already shows its own
    // confirmation screen.
  }
}

/// Real authentication against Supabase, joined with `profiles` and
/// `organizations` to resolve which organization the user acts for.
class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client);

  final sb.SupabaseClient _client;
  AppUser? _current;

  @override
  AppUser? get currentUser => _current;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final sb.AuthResponse response;
    try {
      response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on sb.AuthException catch (e) {
      throw AuthFailure(
        e.statusCode == '400'
            ? 'That email and password don’t match. Check your password or reset it below.'
            : e.message,
      );
    }

    final user = response.user;
    if (user == null) {
      throw const AuthFailure('Sign-in failed. Try again.');
    }

    _current = await _loadProfile(user.id, user.email ?? email.trim());
    return _current!;
  }

  /// Restores the session on cold start, if one is still valid.
  Future<AppUser?> restore() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    try {
      _current = await _loadProfile(user.id, user.email ?? '');
      return _current;
    } on AuthFailure {
      await signOut();
      return null;
    }
  }

  Future<AppUser> _loadProfile(String userId, String email) async {
    final row = await _client
        .from('profiles')
        .select('id, role, org_id, full_name, organizations(name)')
        .eq('id', userId)
        .maybeSingle();

    if (row == null) {
      throw const AuthFailure(
        'This account is not linked to a distributor or dealer yet. '
        'Contact your administrator.',
      );
    }

    final org = row['organizations'];
    return AppUser(
      id: userId,
      email: email,
      orgId: row['org_id'] as String,
      orgName: org is Map ? (org['name'] as String? ?? '') : '',
      role: OrgRole.fromWire(row['role'] as String?),
      fullName: row['full_name'] as String?,
    );
  }

  @override
  Future<void> signOut() async {
    _current = null;
    await _client.auth.signOut();
  }

  @override
  Future<void> sendPasswordReset(String email) =>
      _client.auth.resetPasswordForEmail(email.trim());
}
