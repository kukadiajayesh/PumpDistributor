import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pump_warranty_app/router.dart';
import 'package:pump_warranty_app/state/app_state.dart';
import 'package:pump_warranty_app/theme/app_theme.dart';

/// Every screen id in the prototype's SCREENS index.
const screens = [
  'login',
  'forgot',
  'sent',
  'setPw',
  'aDash',
  'aDist',
  'aDistNew',
  'aDistDone',
  'aDistDetail',
  'aTransfers',
  'aTransferNew',
  'aTransferDone',
  'aTransferDetail',
  'aReturns',
  'aReturnDetail',
  'aSales',
  'aReports',
  'aNotif',
  'aLookup',
  'dDash',
  'dIncoming',
  'dDealers',
  'dDealerNew',
  'dDealerDone',
  'dTransferNew',
  'dStock',
  'dSales',
  'lDash',
  'lSell1',
  'lSell2',
  'lSell3',
  'lSellDone',
  'lSales',
  'lSaleDetail',
  'lRep1',
  'lRep2',
  'lRepDone',
  'lReturnNew',
  'lStock',
  'lLookup',
  'lNotif',
  'sysLoading',
  'sysOffline',
  'sysProfile',
];

void main() {
  // Android reference viewport from the design: 412 x 892.
  const size = Size(412, 892);

  for (final id in screens) {
    testWidgets('renders $id', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final state = AppState();
      state.screen = id;
      state.role = AppState.sectionRole(id) ?? 'dealer';

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: AppRouter(state: state),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        tester.takeException(),
        isNull,
        reason: '$id threw during layout/paint',
      );
    });
  }

  testWidgets('states that only appear after interaction', (tester) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final failures = <String>[];
    Future<void> show(AppState s, String id) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: AppRouter(state: s),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      final e = tester.takeException();
      if (e != null) failures.add('$id → $e');
    }

    addTearDown(() => expect(failures, isEmpty, reason: failures.join('\n')));

    // transfers empty state
    final s1 = AppState()..screen = 'aTransfers';
    s1.setTFilter('created');
    s1.setTFilter('delivered');
    await show(s1, 'aTransfers/empty');

    // return accepted banner
    final s2 = AppState()..screen = 'aReturnDetail';
    s2.acceptReturn();
    await show(s2, 'aReturnDetail/resolved');

    // lookup found + missing
    final s3 = AppState()..screen = 'aLookup';
    s3.setLookup('06260014');
    s3.doLookup();
    await show(s3, 'aLookup/found');
    s3.setLookup('99999999');
    s3.doLookup();
    await show(s3, 'aLookup/missing');

    final s4 = AppState()..screen = 'lLookup';
    s4.setLookup('06260014');
    s4.doLookup();
    await show(s4, 'lLookup/found');

    // dealer stock empty toggle
    final s5 = AppState()..screen = 'lStock';
    s5.toggleStockEmpty();
    await show(s5, 'lStock/empty');

    // sell step 1 valid + invalid serial
    final s6 = AppState()..screen = 'lSell1';
    s6.setSSerial('06260101');
    await show(s6, 'lSell1/inStock');
    s6.setSSerial('06260014');
    await show(s6, 'lSell1/sold');

    // sell step 3 with invoice attached + error
    final s7 = AppState()..screen = 'lSell3';
    s7.attachPhoto();
    await show(s7, 'lSell3/invoice');

    // replace step 1 found / missing
    final s8 = AppState()..screen = 'lRep1';
    s8.setRSerial('06251884');
    await show(s8, 'lRep1/found');
    s8.setRSerial('06250000');
    await show(s8, 'lRep1/missing');

    // incoming confirmed state + toast
    final s9 = AppState()..screen = 'dIncoming';
    s9.confirmDelivery('TRF-2261');
    await show(s9, 'dIncoming/confirmed');

    // reports toast
    final s10 = AppState()..screen = 'aReports';
    s10.flash('Sales register.csv exported to Downloads');
    await show(s10, 'aReports/toast');

    // login error + busy
    final s11 = AppState()..screen = 'login';
    s11.doLogin();
    await show(s11, 'login/error');

    // profile for each role
    for (final role in ['admin', 'dist', 'dealer']) {
      final s = AppState()
        ..screen = 'sysProfile'
        ..role = role;
      await show(s, 'sysProfile/$role');
    }

    // let the toast / sign-in timers expire so teardown sees no pending timers
    await tester.pump(const Duration(seconds: 3));
  });
}
