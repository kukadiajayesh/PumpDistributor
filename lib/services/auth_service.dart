import 'dart:async';

import 'package:app_links/app_links.dart';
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

/// A mailed set-password link has been opened.
///
/// Carries the outcome rather than throwing, because nothing is awaiting it:
/// the link arrives from the operating system at a moment of the recipient's
/// choosing, so a failure has to be something the UI can render, not an
/// exception with no call site to catch it.
class PasswordSetupRequest {
  /// The link verified. A session is open and waiting for a password to be set
  /// on it — the account has no other credential until that happens.
  const PasswordSetupRequest.ready({required this.isInvite}) : failure = null;

  /// The link did not verify. [failure] is already worded for the screen.
  const PasswordSetupRequest.failed(String this.failure) : isInvite = false;

  final String? failure;

  /// True for a first-time invite, false for a password reset. Only affects
  /// wording — both arrive by the same mechanism.
  final bool isInvite;

  bool get isReady => failure == null;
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

  /// Mails a link that opens the app on its set-password screen.
  ///
  /// Deliberately silent about whether [email] is registered: it completes the
  /// same way either way, so nothing about the outcome can be used to work out
  /// which addresses have accounts. Throws only when the request itself could
  /// not be sent.
  Future<void> sendPasswordReset(String email);

  /// Emits when a mailed link has been opened and verified.
  Stream<PasswordSetupRequest> get passwordSetupRequests;

  /// Sets [password] on the session opened by a link, and resolves who it
  /// belongs to. This is the only way an account ever gets a password.
  Future<AppUser> setPassword(String password);

  /// Replaces the signed-in account's password.
  ///
  /// Distinct from [setPassword], which acts on a session a mailed link just
  /// opened and so has nothing to check against. Here the account is already
  /// signed in, and [current] is verified before [next] is written — otherwise
  /// an unattended phone would be enough to take the account over.
  Future<void> changePassword({required String current, required String next});

  /// Sets the signed-in person's own name, and returns the refreshed identity.
  /// Separate from the organization's name — see `PumpRepository`.
  Future<AppUser> updateDisplayName(String name);
}

/// Offline stand-in used when no Supabase project is configured.
///
/// Deliberately keeps the prototype's rule — any email, password `pump1234`,
/// role taken from the email prefix — so the demo buttons and the existing
/// widget tests behave exactly as before.
class InMemoryAuthService implements AuthService {
  static const demoPassword = 'pump1234';

  /// Passwords that have been changed away from [demoPassword], by email.
  /// Without this a change would report success and then be forgotten, which
  /// is a worse lie than not offering the feature.
  final Map<String, String> _passwords = {};

  /// Names set through [updateDisplayName], by email. Held here because
  /// [_demoUserFor] rebuilds the user from scratch on every sign-in.
  final Map<String, String> _names = {};

  AppUser? _current;

  final _setupRequests = StreamController<PasswordSetupRequest>.broadcast();

  /// Set by [simulateLinkOpened], consumed by [setPassword]. Stands in for the
  /// recovery session the real backend would have opened.
  String? _pendingSetupEmail;

  @override
  AppUser? get currentUser => _current;

  @override
  Stream<PasswordSetupRequest> get passwordSetupRequests =>
      _setupRequests.stream;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (password != (_passwords[normalized] ?? demoPassword)) {
      throw const AuthFailure(
        'That email and password don’t match. Check your password or reset it below.',
      );
    }
    _current = _demoUserFor(email);
    return _current!;
  }

  @override
  Future<void> changePassword({
    required String current,
    required String next,
  }) async {
    final email = _current?.email;
    if (email == null) {
      throw const AuthFailure('You are not signed in.');
    }
    if (current != (_passwords[email] ?? demoPassword)) {
      throw const AuthFailure('Your current password is not right.');
    }
    _passwords[email] = next;
  }

  @override
  Future<AppUser> updateDisplayName(String name) async {
    final user = _current;
    if (user == null) {
      throw const AuthFailure('You are not signed in.');
    }
    final trimmed = name.trim();
    _names[user.email] = trimmed;
    _current = user.copyWith(fullName: trimmed);
    return _current!;
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _pendingSetupEmail = null;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    // Nothing to send without a backend; the UI shows its own confirmation.
  }

  /// Drives the set-password flow without a backend, so the screen can be
  /// exercised in the demo build and in tests. Nothing calls this in
  /// production — there, the event comes from a real link.
  void simulateLinkOpened(String email, {bool isInvite = true}) {
    _pendingSetupEmail = email.trim().toLowerCase();
    _setupRequests.add(PasswordSetupRequest.ready(isInvite: isInvite));
  }

  /// The failure half of [simulateLinkOpened].
  void simulateLinkFailed(String reason) {
    _pendingSetupEmail = null;
    _setupRequests.add(PasswordSetupRequest.failed(reason));
  }

  @override
  Future<AppUser> setPassword(String password) async {
    final email = _pendingSetupEmail ?? _current?.email;
    if (email == null) {
      throw const AuthFailure(
        'That link has expired. Ask for a new one and try again.',
      );
    }
    _pendingSetupEmail = null;
    _current = _demoUserFor(email);
    return _current!;
  }

  /// The prototype's role-from-email-prefix rule, shared by [signIn] and
  /// [setPassword] so both arrive at the same identity for the same address.
  AppUser _demoUserFor(String email) {
    final normalized = email.trim().toLowerCase();
    final role = normalized.startsWith('admin')
        ? OrgRole.admin
        : normalized.startsWith('dist')
        ? OrgRole.distributor
        : OrgRole.dealer;

    return AppUser(
      id: 'demo-${role.wire}',
      email: normalized,
      fullName: _names[normalized],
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
  }
}

/// Real authentication against Supabase, joined with `profiles` and
/// `organizations` to resolve which organization the user acts for.
class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client, {AppLinks? links}) {
    _links = links ?? AppLinks();
    // Covers both cold and warm starts: the platform replays the link that
    // launched the app onto this stream, and delivers later ones as they
    // arrive. Errors are swallowed rather than left to crash the zone — a
    // malformed link is the user's problem to be told about, not a fault.
    _linkSub = _links.uriLinkStream.listen(_handleLink, onError: (Object _) {});
  }

  final sb.SupabaseClient _client;
  late final AppLinks _links;
  StreamSubscription<Uri>? _linkSub;

  /// Deliberately not a broadcast controller: a link that launches the app is
  /// verified while the app is still booting, before [AppState] has subscribed.
  /// A broadcast stream would drop that result; this one holds it until the
  /// single listener attaches, then delivers it.
  final _setupRequests = StreamController<PasswordSetupRequest>();

  /// The last token acted on. Guards against handling one link twice — the
  /// tokens are single-use, so a repeat would fail verification and replace a
  /// perfectly good session with an error message.
  String? _lastToken;

  AppUser? _current;

  @override
  AppUser? get currentUser => _current;

  @override
  Stream<PasswordSetupRequest> get passwordSetupRequests =>
      _setupRequests.stream;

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
            // Also what an account that has never set a password gets, and the
            // advice is the same either way: use the link.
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
  ///
  /// Goes through [sb.GoTrueClient.getSession] rather than the synchronous
  /// `currentUser` getter, because the persisted session Supabase restores at
  /// startup is trusted as-is, expired access token and all — the network
  /// refresh that would catch that runs unawaited in the background.
  /// `getSession` waits for that refresh, so a token that expired while the
  /// app was closed doesn't reach [_loadProfile] and fail there instead.
  Future<AppUser?> restore() async {
    final sb.Session? session;
    try {
      session = await _client.auth.getSession();
    } on sb.AuthException {
      return null;
    }
    final user = session?.user;
    if (user == null) return null;
    try {
      _current = await _loadProfile(user.id, user.email ?? '');
      return _current;
    } on AuthFailure {
      await signOut();
      return null;
    } catch (_) {
      // A transient failure here (network drop, PostgREST hiccup) means
      // "not signed in right now", not "Supabase is unreachable" — the
      // caller's broader catch would otherwise mistake it for the latter and
      // fall back to the offline demo backend for the rest of the session.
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
    _lastToken = null;
    await _client.auth.signOut();
  }

  // ------------------------------------------------------ set-password link ---

  /// Handles a `vedarya://auth-callback?token_hash=…&type=recovery` link.
  ///
  /// The token is verified here rather than by letting Supabase's own redirect
  /// handling do it, because the app runs the PKCE flow and a link minted by an
  /// administrator has no code verifier on this device to pair with. Passing
  /// the token hash straight to [sb.GoTrueClient.verifyOTP] needs no verifier.
  Future<void> _handleLink(Uri uri) async {
    if (uri.scheme != 'vedarya') return;

    final token = uri.queryParameters['token_hash'];
    if (token == null || token.isEmpty) {
      _setupRequests.add(
        const PasswordSetupRequest.failed(
          'That link is incomplete. Ask for a new one and open it directly '
          'from the email.',
        ),
      );
      return;
    }
    if (token == _lastToken) return;
    _lastToken = token;

    final isInvite = uri.queryParameters['flow'] != 'reset';

    try {
      await _client.auth.verifyOTP(tokenHash: token, type: sb.OtpType.recovery);
    } on sb.AuthRetryableFetchException {
      // The request never got an answer, so the token is still good. Forget
      // it, or reopening the link as the message suggests would be ignored.
      _lastToken = null;
      _setupRequests.add(
        const PasswordSetupRequest.failed(
          'Could not open that link. Check your connection and try again.',
        ),
      );
      return;
    } on sb.AuthException catch (e) {
      _setupRequests.add(
        PasswordSetupRequest.failed(
          // Expired and already-used both land here, and the recipient cannot
          // tell them apart anyway — the action is identical.
          e.statusCode == '401' ||
                  e.statusCode == '403' ||
                  e.statusCode == '410'
              ? 'That link has expired or has already been used. Ask for a '
                    'new one.'
              : e.message,
        ),
      );
      return;
    } catch (_) {
      // Nothing reached the server, so the token is still good. Forget it,
      // or reopening the link as the message suggests would be ignored.
      _lastToken = null;
      _setupRequests.add(
        const PasswordSetupRequest.failed(
          'Could not open that link. Check your connection and try again.',
        ),
      );
      return;
    }

    _setupRequests.add(PasswordSetupRequest.ready(isInvite: isInvite));
  }

  @override
  Future<AppUser> setPassword(String password) async {
    final sb.UserResponse response;
    try {
      response = await _client.auth.updateUser(
        // `password_set` is what the admin's "Resend password link" control
        // reads. Opening the emailed link also signs the person in, so a
        // sign-in alone cannot tell "opened it" from "chose a password".
        sb.UserAttributes(password: password, data: {'password_set': true}),
      );
    } on sb.AuthException catch (e) {
      throw AuthFailure(
        // GoTrue rejects a password that fails the project's own strength
        // policy, and its message names the rule — more use than anything
        // generic written here.
        e.message,
      );
    }

    final user = response.user;
    if (user == null) {
      throw const AuthFailure(
        'That link is no longer valid. Ask for a new one and try again.',
      );
    }

    _current = await _loadProfile(user.id, user.email ?? '');
    return _current!;
  }

  @override
  Future<void> changePassword({
    required String current,
    required String next,
  }) async {
    final email = _current?.email;
    if (email == null) {
      throw const AuthFailure('You are not signed in.');
    }

    // GoTrue's updateUser will change a password without ever asking for the
    // old one, so the check has to happen here. Re-signing in is the only way
    // to verify it — there is no "confirm password" endpoint — and it reissues
    // the session this call then updates.
    try {
      await _client.auth.signInWithPassword(email: email, password: current);
    } on sb.AuthException {
      throw const AuthFailure('Your current password is not right.');
    }

    try {
      await _client.auth.updateUser(sb.UserAttributes(password: next));
    } on sb.AuthException catch (e) {
      // Names the project's own strength rule when it is what failed, which is
      // more use than anything generic written here.
      throw AuthFailure(e.message);
    }
  }

  @override
  Future<AppUser> updateDisplayName(String name) async {
    final user = _current;
    if (user == null) {
      throw const AuthFailure('You are not signed in.');
    }

    try {
      await _client
          .from('profiles')
          .update({'full_name': name.trim()})
          .eq('id', user.id);
    } on sb.PostgrestException catch (e) {
      throw AuthFailure(e.message);
    }

    _current = await _loadProfile(user.id, user.email);
    return _current!;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    // Through the edge function rather than `resetPasswordForEmail`, so every
    // message the app sends goes out over the same mailer and template.
    // GoTrue's built-in mailer is not configured on this project.
    try {
      await _client.functions.invoke(
        'invite-org',
        body: {'mode': 'reset', 'email': email.trim().toLowerCase()},
      );
    } on sb.FunctionException {
      throw const AuthFailure(
        'Could not send that right now. Check your connection and try again.',
      );
    }
  }

  /// Releases the link subscription. The service normally lives as long as the
  /// process, so this exists for tests and for a torn-down backend.
  Future<void> dispose() async {
    await _linkSub?.cancel();
    _linkSub = null;
    await _setupRequests.close();
  }
}
