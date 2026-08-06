import 'package:flutter_test/flutter_test.dart';
import 'package:pump_warranty_app/state/app_state.dart';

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

    test('system back walks the stack, then homes, then releases to the OS', () {
      final s = AppState()..screen = 'aDash';
      s.user = null;
      s.role = 'admin';
      s.go('aReports'); // pushes aDash
      expect(s.handleSystemBack(), isTrue); // pops to aDash
      expect(s.screen, 'aDash');
      // Signed out: home is 'login', so one more press homes there...
      expect(s.handleSystemBack(), isTrue);
      expect(s.screen, 'login');
      // ...and the next lets the OS close the app.
      expect(s.handleSystemBack(), isFalse);
    });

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
      final s = AppState()
        ..setTStart('0626000a')
        ..setTEnd('06260010');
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

    test('password reset needs a real address', () {
      final s = AppState()..setFpEmail('@');
      s.sendReset();
      expect(s.fpErr, isNotEmpty);
      expect(s.screen, isNot('sent'));

      s.setFpEmail('dealer@saipump.in');
      s.sendReset();
      expect(s.fpErr, isEmpty);
      expect(s.screen, 'sent');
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
      before.attachPhoto();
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

    test('a restored payload cannot re-enter the app without a session', () {
      final before = AppState()..screen = 'aReports';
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

    test('a vanished row sends the user to the list instead of a wrong one',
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
    });
  });
}
