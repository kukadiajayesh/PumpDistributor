import 'package:flutter_test/flutter_test.dart';
import 'package:pump_warranty_app/models/app_user.dart';
import 'package:pump_warranty_app/models/organization.dart';
import 'package:pump_warranty_app/services/auth_service.dart';
import 'package:pump_warranty_app/state/app_state.dart';

/// The path a distributor or dealer takes from an emailed link to being signed
/// in, and the ways it can fail.
///
/// No password is generated for anyone any more, so this flow is the *only*
/// way an account ever acquires one. Everything here is about it either working
/// or saying plainly that it did not.
void main() {
  group('arriving from a link', () {
    test('a verified invite opens the set-password screen', () async {
      final auth = InMemoryAuthService();
      final s = AppState(auth: auth);

      auth.simulateLinkOpened('owner@shivneriagro.in');
      await pumpEventQueue();

      expect(s.screen, 'setPw');
      expect(s.spIsInvite, isTrue);
      // Nothing behind it: the user got here from their inbox.
      expect(s.history, isEmpty);
    });

    test('a reset link words itself differently', () async {
      final auth = InMemoryAuthService();
      final s = AppState(auth: auth);

      auth.simulateLinkOpened('owner@shivneriagro.in', isInvite: false);
      await pumpEventQueue();

      expect(s.screen, 'setPw');
      expect(s.spIsInvite, isFalse);
    });

    test('an expired link lands on sign-in and says why', () async {
      final auth = InMemoryAuthService();
      final s = AppState(auth: auth);

      auth.simulateLinkFailed('That link has expired.');
      await pumpEventQueue();

      // Not the set-password screen: there is no session behind it, so the
      // form could not have worked.
      expect(s.screen, 'login');
      expect(s.toast, contains('expired'));
    });

    test('the system back button cannot escape the screen', () async {
      final auth = InMemoryAuthService();
      final s = AppState(auth: auth);

      auth.simulateLinkOpened('owner@shivneriagro.in');
      await pumpEventQueue();

      // Nothing to pop and no session yet, so the press falls through to the
      // OS rather than dropping the user somewhere they cannot act.
      expect(s.handleSystemBack(), isFalse);
      expect(s.screen, 'setPw');
    });
  });

  group('choosing a password', () {
    Future<(AppState, InMemoryAuthService)> atSetPassword() async {
      final auth = InMemoryAuthService();
      final s = AppState(auth: auth);
      auth.simulateLinkOpened('dealer@saipump.in');
      await pumpEventQueue();
      return (s, auth);
    }

    test('too short is refused before any round-trip', () async {
      final (s, _) = await atSetPassword();

      s
        ..setSpPw('short')
        ..setSpConfirm('short');
      await s.submitNewPassword();

      expect(s.spErr, contains('${AppState.minPasswordLength} characters'));
      expect(s.screen, 'setPw');
      expect(s.user, isNull);
    });

    test('a mismatch is refused', () async {
      final (s, _) = await atSetPassword();

      s
        ..setSpPw('correcthorse')
        ..setSpConfirm('correcthorsr');
      await s.submitNewPassword();

      expect(s.spErr, contains('match'));
      expect(s.screen, 'setPw');
      expect(s.user, isNull);
    });

    test('a good password signs the user in and clears the fields', () async {
      final (s, _) = await atSetPassword();

      s
        ..setSpPw('correcthorse')
        ..setSpConfirm('correcthorse');
      await s.submitNewPassword();

      expect(s.spErr, isEmpty);
      expect(s.user, isNotNull);
      expect(s.user!.email, 'dealer@saipump.in');
      expect(s.screen, s.user!.homeScreen);
      expect(s.toast, contains('Password set'));

      // Nothing typed here is left lying on the state.
      expect(s.spPw, isEmpty);
      expect(s.spConfirm, isEmpty);
    });

    test('a rejected password is reported and keeps the screen', () async {
      final auth = _RejectingAuthService();
      final s = AppState(auth: auth);
      auth.simulateLinkOpened('dealer@saipump.in');
      await pumpEventQueue();

      s
        ..setSpPw('correcthorse')
        ..setSpConfirm('correcthorse');
      await s.submitNewPassword();

      expect(s.spErr, 'Password is too weak.');
      expect(s.screen, 'setPw');
      expect(s.user, isNull);
    });
  });

  group('surviving a restart', () {
    test('a restored setPw stays put rather than entering the app', () async {
      final auth = InMemoryAuthService();
      final before = AppState(auth: auth);
      auth.simulateLinkOpened('dealer@saipump.in');
      await pumpEventQueue();
      expect(before.screen, 'setPw');

      final after = AppState(auth: InMemoryAuthService())
        ..restoreFrom(before.toRestorationMap(), signedIn: true);

      // The account still has no password. Dropping the user into the app
      // would strand them once this session lapsed — unlike the two "created"
      // confirmations, which are bounced because they report a spent outcome.
      expect(after.screen, 'setPw');
    });

    test('without a session it falls back to sign-in like everything else',
        () async {
      final auth = InMemoryAuthService();
      final before = AppState(auth: auth);
      auth.simulateLinkOpened('dealer@saipump.in');
      await pumpEventQueue();

      final after = AppState()
        ..restoreFrom(before.toRestorationMap(), signedIn: false);

      expect(after.screen, 'login');
    });
  });

  group('resending an invite', () {
    test('goes through the repository and closes the sheet', () async {
      final s = AppState();
      s.distributors = await s.repository.directory(OrgRole.distributor);
      expect(s.distributors, isNotEmpty);

      s.openManage(s.distributors.first);
      await s.resendOrgInvite();

      expect(s.manageOrg, isNull);
      expect(s.toast, contains('password link sent'));
      expect(s.resendingInvite, isFalse);
    });

    test('a refusal keeps the sheet open with the reason on it', () async {
      final s = AppState();

      // An org the repository does not know. Stands in for a record the caller
      // is not allowed to re-issue for — the sheet has to stay put and say so,
      // not close as though something had been sent.
      s.openManage(
        const OrgSummary(
          org: Organization(
            id: 'DLR-000',
            role: OrgRole.dealer,
            name: 'Ghost Traders',
          ),
        ),
      );
      await s.resendOrgInvite();

      expect(s.manageOrg, isNotNull);
      expect(s.moErr, isNotEmpty);
      expect(s.resendingInvite, isFalse);
      expect(s.toast, isNot(contains('password link sent')));
    });
  });
}

/// Stands in for GoTrue refusing a password that fails the project's strength
/// policy — the server has the final say, whatever the client checked.
class _RejectingAuthService extends InMemoryAuthService {
  @override
  Future<AppUser> setPassword(String password) async {
    throw const AuthFailure('Password is too weak.');
  }
}
