import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vedarya/services/auth_service.dart';
import 'package:vedarya/state/app_state.dart';

/// Covers the four areas audited: back navigation, submit validation,
/// notification delivery, and surviving an Activity restart.
void main() {
  group('back navigation', () {
    test('pops to the previous screen and restores the role with it', () {
      final s = AppState()
        ..role = 'dist'
        ..screen = 'dDash';
      s.go('dNotif'); // role-neutral detour
      expect(s.screen, 'dNotif');
      s.back();
      expect(s.screen, 'dDash');
      expect(s.role, 'dist', reason: 'must not be left in the dealer shell');
    });

    test('empty stack falls back to the role home, not the admin one', () {
      final s = AppState()
        ..role = 'dealer'
        ..screen = 'lStock';
      s.history.clear();
      s.user = null;
      s.back();
      expect(s.screen, 'login'); // no session -> sign-in
    });

    test('tab switches do not pile up on the back stack', () {
      final s = AppState()..screen = 'aDash';
      for (final t in ['aTransfers', 'aDist', 'aReturns', 'aSales', 'aDash']) {
        s.go(t, asRoot: true);
      }
      expect(s.history, isEmpty);
    });

    test(
      'system back walks the stack, then homes, then releases to the OS',
      () {
        final s = AppState()..screen = 'aDash';
        s.user = null;
        s.role = 'admin';
        s.go('aLookup'); // pushes aDash
        expect(s.handleSystemBack(), isTrue); // pops to aDash
        expect(s.screen, 'aDash');
        // Signed out: home is 'login', so one more press homes there...
        expect(s.handleSystemBack(), isTrue);
        expect(s.screen, 'login');
        // ...and the next lets the OS close the app.
        expect(s.handleSystemBack(), isFalse);
      },
    );

    test('signing out leaves nothing to walk back into', () {
      final s = AppState()..screen = 'sysProfile';
      s.signOut();
      expect(s.history, isEmpty);
      expect(s.screen, 'login');
      expect(s.handleSystemBack(), isFalse);
    });
  });

  group('submit validation', () {
    test('a non-numeric serial is rejected, not parsed', () async {
      final s = AppState();
      await s.bootstrap();
      s.setTTo(s.distributors.first.id);
      s.setTStart('0626000a');
      s.setTEnd('06260010');
      await s.createTransfer(); // used to throw FormatException
      expect(s.tErr, contains('8 digits'));
    });

    test('mobile must be exactly ten digits, however spaced', () {
      expect(AppState.isValidMobile('9860422317'), isTrue);
      expect(AppState.isValidMobile('98604 22317'), isTrue);
      expect(AppState.isValidMobile('123456789012'), isFalse); // 12 digits
      expect(AppState.isValidMobile('12345678'), isFalse);
      expect(AppState.isValidMobile('  1234 5678  '), isFalse); // 8 digits
    });

    test('password reset needs a real address', () async {
      final s = AppState()..setFpEmail('@');
      await s.sendReset();
      expect(s.fpErr, isNotEmpty);
      expect(s.screen, isNot('sent'));

      s.setFpEmail('dealer@saipump.in');
      await s.sendReset();
      expect(s.fpErr, isEmpty);
      expect(s.screen, 'sent');
    });

    test('password reset reaches the auth service', () async {
      // It used to reach nothing: sendReset validated the address and
      // navigated to the confirmation screen without asking the backend for
      // anything, so "Check your email" was a promise the app never kept.
      final auth = _RecordingAuthService();
      final s = AppState(auth: auth)..setFpEmail('dealer@saipump.in');

      await s.sendReset();

      expect(auth.resetRequests, ['dealer@saipump.in']);
      expect(s.screen, 'sent');
    });

    test('a reset that cannot be sent does not claim it was', () async {
      final auth = _RecordingAuthService(failWith: 'No connection.');
      final s = AppState(auth: auth)..setFpEmail('dealer@saipump.in');

      await s.sendReset();

      expect(s.fpErr, 'No connection.');
      expect(s.screen, isNot('sent'));
    });
  });

  group('onboarding', () {
    test(
      'a distributor cannot be created without a deliverable address',
      () async {
        final s = AppState()
          ..setNdName('Deccan Pumps')
          ..setNdPlace('Pune, MH')
          ..setNdMobile('9860422317')
          ..setNdGst('27AABCD9999Z1Z9');

        // Blank.
        await s.saveDist();
        expect(s.ndErr, contains('email'));
        expect(s.screen, isNot('aDistDone'));
        expect(s.ndEmailError, isTrue);

        // Present but not an address — the set-password link would go nowhere.
        s.setNdEmail('owner@localhost');
        await s.saveDist();
        expect(s.ndErr, contains('email'));
        expect(s.screen, isNot('aDistDone'));
      },
    );

    test('a dealer cannot be created without a deliverable address', () async {
      final s = AppState()
        ..setDdName('Sai Pump Center')
        ..setDdPlace('Sinnar')
        ..setDdMobile('9970012238');

      await s.saveDealer();
      expect(s.ddErr, contains('email'));
      expect(s.screen, isNot('dDealerDone'));
      expect(s.ddEmailError, isTrue);
    });

    test(
      'creating a dealer lands on the confirmation with its id and address',
      () async {
        final s = AppState()
          ..setDdName('Shivneri Agro')
          ..setDdPlace('Junnar')
          ..setDdMobile('9860422317')
          ..setDdEmail('Owner@ShivneriAgro.in');

        await s.saveDealer();

        expect(s.ddErr, isEmpty);
        expect(s.screen, 'dDealerDone');
        expect(s.orgDoneId, startsWith('DLR-'));
        expect(s.orgDoneName, 'Shivneri Agro');
        expect(s.orgDoneEmail, 'owner@shivneriagro.in');
        expect(s.orgDoneIsDealer, isTrue);
        expect(s.orgDoneBack, 'dDealers');

        // The form is emptied so the next Add starts clean.
        expect(s.ddName, isEmpty);
        expect(s.ddEmail, isEmpty);
      },
    );

    test('creating a distributor lands on the admin confirmation', () async {
      final s = AppState()
        ..setNdName('Deccan Pumps')
        ..setNdPlace('Pune, MH')
        ..setNdMobile('9860422317')
        ..setNdEmail('owner@deccanpumps.in')
        ..setNdGst('27AABCD9999Z1Z9');

      await s.saveDist();

      expect(s.ndErr, isEmpty);
      expect(s.screen, 'aDistDone');
      expect(s.orgDoneId, startsWith('DST-'));
      expect(s.orgDoneIsDealer, isFalse);
      expect(s.orgDoneBack, 'aDist');
    });

    test(
      'a duplicate address is surfaced on the form, not swallowed',
      () async {
        final s = AppState()
          ..setDdName('Copycat Pumps')
          ..setDdPlace('Sinnar')
          ..setDdMobile('9860422317')
          // Already held by DLR-108 in the seeded data.
          ..setDdEmail('dealer@saipump.in');

        await s.saveDealer();

        expect(s.ddErr, contains('already has an account'));
        expect(s.screen, isNot('dDealerDone'));
        // Still filled in, so the address can be corrected rather than retyped.
        expect(s.ddName, 'Copycat Pumps');
      },
    );

    test('sign-out clears the address left on the confirmation', () async {
      final s = AppState()
        ..setDdName('Shivneri Agro')
        ..setDdPlace('Junnar')
        ..setDdMobile('9860422317')
        ..setDdEmail('owner@shivneriagro.in');
      await s.saveDealer();
      expect(s.orgDoneEmail, isNotEmpty);

      await s.signOut();
      expect(s.orgDoneEmail, isEmpty);
      expect(s.orgDoneId, isEmpty);
    });
  });

  group('notifications', () {
    test('a success flash survives the navigation that follows it', () {
      final s = AppState()..flash('DST-021 added');
      s.go('aDist'); // exactly what saveDist() does
      expect(s.toast, 'DST-021 added');
      s.go('aDash'); // the next hop clears it
      expect(s.toast, isEmpty);
    });

    test('opening the list marks it read and clears the badge', () async {
      final s = AppState();
      await s.bootstrap();
      expect(s.hasUnreadNotifications, isTrue);
      s.go('lNotif');
      await Future<void>.delayed(Duration.zero);
      expect(s.hasUnreadNotifications, isFalse);
    });
  });

  group('restoration across process death', () {
    testWidgets('an in-progress sale survives an Activity restart', (t) async {
      final before = AppState()
        ..setSSerial('06260101')
        ..setSName('Ramesh Patil')
        ..setSMobile('9860422317')
        ..setSWarranty(24);
      await before.attachInvoiceBytes(Uint8List.fromList(const [1, 2, 3]));
      before.screen = 'lSell3';

      final payload = before.toRestorationMap();

      // The process is killed; a fresh object is built from the saved Bundle.
      final after = AppState();
      await after.bootstrap();
      after.user = before.user;
      after.restoreFrom(payload, signedIn: true);

      expect(after.sSerial, '06260101');
      expect(after.sName, 'Ramesh Patil');
      expect(after.sMobile, '9860422317');
      expect(after.sWarranty, 24);
      expect(after.sInvoice, isNotEmpty);
      expect(after.screen, 'lSell3');
      await t.pump(Duration.zero);
    });

    testWidgets('a half-typed onboarding form keeps its address', (t) async {
      final before = AppState()
        ..setNdName('Deccan Pumps')
        ..setNdMobile('9860422317')
        ..setNdEmail('owner@deccanpumps.in')
        ..setNdPlace('Pune, MH')
        ..setNdGst('27AABCD9999Z1Z9')
        ..setDdName('Shivneri Agro')
        ..setDdEmail('owner@shivneriagro.in');
      before.screen = 'aDistNew';

      final after = AppState();
      await after.bootstrap();
      after.user = before.user;
      after.restoreFrom(before.toRestorationMap(), signedIn: true);

      expect(after.ndEmail, 'owner@deccanpumps.in');
      expect(after.ndName, 'Deccan Pumps');
      expect(after.ddEmail, 'owner@shivneriagro.in');
      expect(after.screen, 'aDistNew');
      await t.pump(Duration.zero);
    });

    testWidgets('the created-confirmation is not resurrected', (t) async {
      // Its fields are deliberately not persisted, so re-showing it would
      // announce an email that was sent before the process died.
      final before = AppState()
        ..setDdName('Shivneri Agro')
        ..setDdPlace('Junnar')
        ..setDdMobile('9860422317')
        ..setDdEmail('owner@shivneriagro.in');
      await before.saveDealer();
      expect(before.screen, 'dDealerDone');

      final after = AppState();
      await after.bootstrap();
      after.user = before.user;
      after.restoreFrom(before.toRestorationMap(), signedIn: true);

      expect(after.screen, 'dDealers');
      expect(after.orgDoneId, isEmpty);
      await t.pump(Duration.zero);
    });

    test('a restored payload cannot re-enter the app without a session', () {
      final before = AppState()..screen = 'aLookup';
      final after = AppState()
        ..restoreFrom(before.toRestorationMap(), signedIn: false);
      expect(after.screen, 'login');
      expect(after.history, isEmpty);
    });

    /// Transfers belong to the admin org, so these two sign in as admin.
    Future<AppState> signedInAdmin() async {
      final s = AppState()
        ..setEmail('admin@saipump.in')
        ..setPw('pump1234');
      await s.doLogin();
      await s.bootstrap();
      return s;
    }

    test('the exact row is restored, not the first one in the list', () async {
      final before = await signedInAdmin();
      expect(before.transfers.length, greaterThan(1));
      final wanted = before.transfers[1]; // deliberately not .first
      before.openTransfer(wanted);

      final after = await signedInAdmin();
      after.restoreFrom(before.toRestorationMap(), signedIn: true);
      await after.bootstrap(); // resolves the pending id

      expect(after.selectedTransfer?.id, wanted.id);
      expect(after.screen, 'aTransferDetail');
    });

    test(
      'a vanished row sends the user to the list instead of a wrong one',
      () async {
        final before = await signedInAdmin();
        final payload = {
          ...before.toRestorationMap(),
          'screen': 'aTransferDetail',
          'sel': {'transfer': 'TRF-does-not-exist'},
        };

        final after = await signedInAdmin();
        after.restoreFrom(payload, signedIn: true);
        await after.bootstrap();

        expect(after.selectedTransfer, isNull);
        expect(after.screen, 'aTransfers');
        expect(after.toast, contains('no longer available'));
      },
    );
  });
}

/// Records what the reset flow asks of the auth layer, and can be told to
/// fail — the in-memory service succeeds silently, which cannot distinguish
/// "sent" from "never called".
class _RecordingAuthService extends InMemoryAuthService {
  _RecordingAuthService({this.failWith});

  /// Message to throw instead of completing, or null to succeed.
  final String? failWith;

  final List<String> resetRequests = [];

  @override
  Future<void> sendPasswordReset(String email) async {
    resetRequests.add(email);
    if (failWith != null) throw AuthFailure(failWith!);
  }
}
