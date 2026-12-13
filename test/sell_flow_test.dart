import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vedarya/repositories/in_memory_pump_repository.dart';
import 'package:vedarya/services/auth_service.dart';
import 'package:vedarya/state/app_state.dart';

/// Drives the dealer sell flow through AppState the way the screens do, to
/// check the state machine agrees with the repository underneath it.
void main() {
  late AppState state;

  /// Lets the in-flight repository futures complete.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() async {
    state = AppState();
    await state.refreshStock();
  });

  tearDown(() => state.dispose());

  test('dealer stock loads on construction', () async {
    expect(state.stockCount, 46);
    expect(state.stockSerials, hasLength(8));
    expect(state.stockRemaining, 38);
    expect(state.stockIsEmpty, isFalse);
  });

  test('empty-state toggle masks the loaded stock without losing it', () {
    state.toggleStockEmpty();
    expect(state.stockCount, 0);
    expect(state.stockIsEmpty, isTrue);
    expect(state.stockSerials, isEmpty);

    state.toggleStockEmpty();
    expect(state.stockCount, 46);
  });

  group('serial check', () {
    test('a serial in stock becomes sellable once checked', () async {
      state.setSSerial('06260105');
      // Nothing is known until the check comes back.
      expect(state.sIn, isFalse);
      expect(state.sBad, isFalse);

      await settle();

      expect(state.sIn, isTrue);
      expect(state.sBad, isFalse);
      expect(state.sModelLabel, isNot('—'));
    });

    test('an already-sold serial reports who bought it', () async {
      state.setSSerial('06260014');
      await settle();

      expect(state.sIn, isFalse);
      expect(state.sBad, isTrue);
      expect(state.sMsg, contains('Ramesh Patil'));
    });

    test('another dealer serial is rejected', () async {
      state.setSSerial('06260150');
      await settle();

      expect(state.sBad, isTrue);
      expect(state.sMsg, contains('not in your stock'));
    });

    test('an incomplete serial triggers no check', () async {
      state.setSSerial('062601');
      await settle();

      expect(state.serialCheck, isNull);
      expect(state.sIn, isFalse);
      expect(state.sBad, isFalse);
    });

    test('the last keystroke wins when checks overlap', () async {
      state.setSSerial('06260014'); // sold
      state.setSSerial('06260105'); // in stock
      await settle();

      expect(state.sIn, isTrue, reason: 'stale sold-result must not win');
    });

    test('picking from stock chips fills and checks the serial', () async {
      state.pickStockSerial('06260107');
      await settle();

      expect(state.sSerial, '06260107');
      expect(state.sIn, isTrue);
    });
  });

  group('navigation guards', () {
    test('step 1 does not advance until the serial is confirmed', () async {
      state.setSSerial('06260014'); // sold
      await settle();

      state.toSell2();
      expect(state.screen, isNot('lSell2'));
    });

    test('step 2 requires a farmer name and mobile', () async {
      state.setSName('');
      state.toSell3();
      expect(state.sErr, contains('Farmer name'));

      state.setSName('Ramesh Kadam');
      state.setSMobile('123');
      state.toSell3();
      expect(state.sErr, contains('10-digit'));

      state.setSMobile('9876543210');
      state.toSell3();
      expect(state.screen, 'lSell3');
    });
  });

  group('completing a sale', () {
    Future<void> fillValidSale(String serial) async {
      state.setSSerial(serial);
      await settle();
      state.toSell2();
      state.setSName('Ramesh Kadam');
      state.setSMobile('9876543210');
      state.setSWarranty(6);
      state.toSell3();
    }

    test('an invoice is required', () async {
      await fillValidSale('06260120');

      await state.completeSale();

      expect(state.sInvErr, contains('invoice'));
      expect(state.screen, isNot('lSellDone'));
      expect(state.lastSale, isNull);
    });

    test('a valid sale is persisted and removed from stock', () async {
      await fillValidSale('06260121');
      await state.attachInvoiceBytes(Uint8List.fromList(const [1, 2, 3]));

      await state.completeSale();
      await settle();

      expect(state.screen, 'lSellDone');
      expect(state.lastSale, isNotNull);
      expect(state.lastSale!.serial, '06260121');
      expect(state.lastSale!.warrantyMonths, 6);

      // The confirmation card reads back from the stored row.
      expect(state.saleSerialShown, '06260121');
      expect(state.saleFarmerShown, 'Ramesh Kadam');
      expect(state.saleWarrantyEndShown, state.lastSale!.warrantyEndLabel);

      // And the serial is gone from stock.
      expect(state.stockCount, 45);
      expect(state.stockSerials, isNot(contains('06260121')));
    });

    test('selling the same serial twice surfaces the conflict', () async {
      await fillValidSale('06260122');
      await state.attachInvoiceBytes(Uint8List.fromList(const [1, 2, 3]));
      await state.completeSale();
      await settle();

      // A second device that still had the old stock list tries the same one.
      final second = AppState(repository: state.repository);
      addTearDown(second.dispose);
      await second.refreshStock();
      second.setSSerial('06260122');
      await settle();
      second.setSName('Someone Else');
      second.setSMobile('9000000000');
      await second.attachInvoiceBytes(Uint8List.fromList(const [1, 2, 3]));

      await second.completeSale();

      expect(second.screen, isNot('lSellDone'));
      expect(second.sInvErr, contains('already been sold'));
      expect(second.lastSale, isNull);
    });

    test('starting another sale clears the previous one', () async {
      await fillValidSale('06260123');
      await state.attachInvoiceBytes(Uint8List.fromList(const [1, 2, 3]));
      await state.completeSale();
      await settle();

      state.startNewSale();

      expect(state.screen, 'lSell1');
      expect(state.sSerial, isEmpty);
      expect(state.sName, isEmpty);
      expect(state.sInvoice, isEmpty);
      expect(state.lastSale, isNull);
      expect(state.serialCheck, isNull);
    });
  });

  group('authentication', () {
    test('a wrong password is rejected', () async {
      state.setEmail('dealer@saipump.in');
      state.setPw('wrong');

      await state.doLogin();

      expect(state.user, isNull);
      expect(state.authErr, isNotEmpty);
      expect(state.screen, isNot('lDash'));
    });

    test('missing credentials are caught before hitting the backend', () async {
      state.setEmail('');
      state.setPw('');

      await state.doLogin();

      expect(state.authErr, contains('Enter both'));
    });

    test('each demo account lands on its own home screen', () async {
      for (final (email, home, role) in const [
        ('admin@pumpco.in', 'aDash', 'admin'),
        ('distributor@krishnaagri.in', 'dDash', 'dist'),
        ('dealer@saipump.in', 'lDash', 'dealer'),
      ]) {
        final s = AppState();
        addTearDown(s.dispose);
        s.setEmail(email);
        s.setPw(InMemoryAuthService.demoPassword);

        await s.doLogin();

        expect(s.screen, home, reason: '$email should land on $home');
        expect(s.role, role);
        expect(s.user?.email, email);
      }
    });

    test('signing in scopes stock to that user organization', () async {
      final s = AppState();
      addTearDown(s.dispose);
      s.setEmail('dealer@saipump.in');
      s.setPw(InMemoryAuthService.demoPassword);

      await s.doLogin();
      await s.refreshStock();

      expect(s.orgId, DemoOrgs.dealer);
      expect(s.stockCount, 46);
    });

    test('signing out clears the session and cached stock', () async {
      state.setEmail('dealer@saipump.in');
      state.setPw(InMemoryAuthService.demoPassword);
      await state.doLogin();

      await state.signOut();

      expect(state.user, isNull);
      expect(state.stock, isNull);
      expect(state.screen, 'login');
    });
  });
}
