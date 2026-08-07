import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pump_warranty_app/router.dart';
import 'package:pump_warranty_app/services/auth_service.dart';
import 'package:pump_warranty_app/state/app_state.dart';
import 'package:pump_warranty_app/theme/app_theme.dart';

/// The render tests only assert that screens do not throw. These assert that
/// the wired screens actually show data that came from the repository, so a
/// regression back to hard-coded values would fail rather than pass quietly.
/// Mirrors what `_AppRoot` does in main.dart: listens to the state and rebuilds
/// on change. Without this the router, being stateless, never sees updates.
class _Host extends StatefulWidget {
  const _Host({required this.state});
  final AppState state;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onChange);
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.state.removeListener(_onChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildAppTheme(),
    home: AppRouter(state: widget.state),
  );
}

void main() {
  const size = Size(412, 892);

  Future<AppState> pumpScreen(WidgetTester tester, String screen) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final state = AppState()..screen = screen;
    addTearDown(state.dispose);

    await tester.pumpWidget(_Host(state: state));
    // Let the stock load resolve and the tree rebuild.
    await tester.pump(const Duration(milliseconds: 50));
    return state;
  }

  /// Signs in first, so the loaded data is scoped to that role, then opens
  /// [screen]. Admin and distributor screens need this — a bare `AppState()`
  /// bootstraps as the demo dealer.
  Future<AppState> pumpAs(
    WidgetTester tester,
    String email,
    String screen,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final state = AppState();
    addTearDown(state.dispose);

    state.setEmail(email);
    state.setPw(InMemoryAuthService.demoPassword);
    await state.doLogin();
    await state.bootstrap();
    state.screen = screen;

    await tester.pumpWidget(_Host(state: state));
    await tester.pump(const Duration(milliseconds: 50));
    return state;
  }

  group('dealer stock screen', () {
    testWidgets('shows the count and range from the repository', (
      tester,
    ) async {
      await pumpScreen(tester, 'lStock');

      expect(find.text('46'), findsOneWidget);
      expect(find.text('06260101 – 06260146'), findsOneWidget);
      // Range is labelled with the transfer that delivered it.
      expect(find.textContaining('TRF-D-0881'), findsOneWidget);
      expect(find.textContaining('+ 38 more serials'), findsOneWidget);
    });

    testWidgets('count drops after a sale', (tester) async {
      final state = await pumpScreen(tester, 'lStock');

      await state.repository.recordSale(
        serial: '06260101',
        orgId: state.orgId,
        farmerName: 'Test Farmer',
        farmerMobile: '9000000000',
        warrantyMonths: 12,
      );
      await state.refreshStock();
      await tester.pump();

      expect(find.text('45'), findsOneWidget);
      expect(find.text('46'), findsNothing);
    });

    testWidgets('empty state appears when nothing is held', (tester) async {
      final state = await pumpScreen(tester, 'lStock');

      state.toggleStockEmpty();
      await tester.pump();

      expect(find.text('0'), findsOneWidget);
      expect(find.text('No stock on hand'), findsOneWidget);
    });
  });

  group('sell step 1', () {
    testWidgets('offers real serials as pick-from-stock chips', (tester) async {
      await pumpScreen(tester, 'lSell1');

      expect(find.text('06260101'), findsWidgets);
      expect(find.text('06260108'), findsWidgets);
    });

    testWidgets('confirms an in-stock serial with its model and batch', (
      tester,
    ) async {
      final state = await pumpScreen(tester, 'lSell1');

      state.setSSerial('06260105');
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('In your stock · not yet sold'), findsOneWidget);
      expect(find.text('V4 · 1.5 HP · 12 stage'), findsOneWidget);
      expect(find.text('0626 · week 26'), findsOneWidget);
    });

    testWidgets('rejects an already-sold serial and names the buyer', (
      tester,
    ) async {
      final state = await pumpScreen(tester, 'lSell1');

      state.setSSerial('06260014');
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('In your stock · not yet sold'), findsNothing);
      expect(find.textContaining('Ramesh Patil'), findsOneWidget);
    });

    testWidgets('rejects a serial held by another dealer', (tester) async {
      final state = await pumpScreen(tester, 'lSell1');

      state.setSSerial('06260150');
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('not in your stock'), findsOneWidget);
    });
  });

  group('admin screens', () {
    const admin = 'admin@pumpco.in';

    testWidgets('dashboard shows real counts, not the design placeholders', (
      tester,
    ) async {
      final state = await pumpAs(tester, admin, 'aDash');

      expect(state.metrics.pendingReturns, 3);
      expect(find.text('3'), findsWidgets);
      // The prototype's hard-coded figures must be gone.
      expect(find.text('1,248'), findsNothing);
      expect(find.text('3,410'), findsNothing);
      expect(find.textContaining('across 4 distributors'), findsOneWidget);
    });

    testWidgets('transfers list shows seeded transfers and filters', (
      tester,
    ) async {
      final state = await pumpAs(tester, admin, 'aTransfers');

      expect(find.text('TRF-2261'), findsOneWidget);
      expect(find.text('06260001 – 06260100'), findsOneWidget);

      state.setTFilter('created');
      await tester.pump();

      expect(
        find.text('TRF-2261'),
        findsNothing,
        reason: 'that one is delivered',
      );
      expect(find.text('TRF-2259'), findsOneWidget);
    });

    testWidgets('returns queue lists escalations with their age', (
      tester,
    ) async {
      await pumpAs(tester, admin, 'aReturns');

      expect(find.text('06259901'), findsOneWidget);
      expect(find.text('Motor winding burnt'), findsOneWidget);
      expect(
        find.textContaining('Sai Pump Center · 6 days ago'),
        findsOneWidget,
      );
    });

    testWidgets('accepting an escalation updates the detail screen', (
      tester,
    ) async {
      final state = await pumpAs(tester, admin, 'aReturns');

      state.openReturn(state.returns.firstWhere((r) => r.id == 'RTN-0042'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Accept return'), findsOneWidget);

      await state.acceptReturn();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Accept return'), findsNothing);
      expect(find.textContaining('Credit note issued'), findsOneWidget);
      expect(state.selectedReturn!.isAccepted, isTrue);

      // Let the confirmation toast expire so teardown sees no pending timer.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('distributor directory shows counts and searches', (
      tester,
    ) async {
      final state = await pumpAs(tester, admin, 'aDist');

      expect(find.text('Krishna Agri Distributors'), findsOneWidget);
      expect(find.textContaining('4 dealers'), findsOneWidget);

      state.setQ('godavari');
      await tester.pump();

      expect(find.text('Krishna Agri Distributors'), findsNothing);
      expect(find.text('Godavari Pumps & Motors'), findsOneWidget);
    });

    testWidgets('serial trace renders the real chain of custody', (
      tester,
    ) async {
      final state = await pumpAs(tester, admin, 'aLookup');

      state.setLookup('06260014');
      await state.doLookup();
      await tester.pump(const Duration(milliseconds: 50));

      // The timeline and eyebrow labels render their text uppercased.
      expect(find.text('MANUFACTURED'), findsOneWidget);
      expect(find.text('ADMIN → DISTRIBUTOR'), findsOneWidget);
      expect(find.text('SOLD TO FARMER'), findsOneWidget);
      expect(find.text('WARRANTY ACTIVE'), findsOneWidget);
      expect(find.textContaining('12 months'), findsOneWidget);
    });

    testWidgets('an unknown serial reports not found', (tester) async {
      final state = await pumpAs(tester, admin, 'aLookup');

      state.setLookup('99999999');
      await state.doLookup();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Serial not found'), findsOneWidget);
    });
  });

  group('distributor screens', () {
    const distributor = 'distributor@krishnaagri.in';

    testWidgets('incoming lists transfers addressed to this distributor', (
      tester,
    ) async {
      await pumpAs(tester, distributor, 'dIncoming');

      expect(find.text('TRF-2264'), findsOneWidget);
      expect(find.text('Confirm delivery'), findsWidgets);
    });

    testWidgets('confirming a delivery adds the range to stock', (
      tester,
    ) async {
      final state = await pumpAs(tester, distributor, 'dIncoming');
      final before = state.stockCount;

      await state.confirmDelivery('TRF-2264');
      await tester.pump(const Duration(milliseconds: 50));

      expect(state.stockCount, before + 150);
      expect(
        find.textContaining('150 units added to your stock'),
        findsWidgets,
      );

      // Let the confirmation toast expire so teardown sees no pending timer.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('dealers list shows each dealer stock and sales', (
      tester,
    ) async {
      await pumpAs(tester, distributor, 'dDealers');

      expect(find.text('Sai Pump Center'), findsOneWidget);
      expect(find.textContaining('46 in stock'), findsOneWidget);
      expect(find.textContaining('0 in stock'), findsOneWidget);
    });
  });

  group('onboarding confirmation', () {
    testWidgets('a new dealer card shows the id and where the password went', (
      tester,
    ) async {
      final state = await pumpAs(
        tester,
        'distributor@krishnaagri.in',
        'dDealerNew',
      );

      state
        ..setDdName('Shivneri Agro')
        ..setDdPlace('Junnar')
        ..setDdMobile('9860422317')
        ..setDdEmail('owner@shivneriagro.in');
      await state.saveDealer();
      await tester.pump(const Duration(milliseconds: 50));

      expect(state.screen, 'dDealerDone');
      expect(find.text('Dealer created'), findsOneWidget);
      expect(find.text('DEALER ID'), findsOneWidget);
      expect(find.text(state.orgDoneId), findsOneWidget);
      expect(find.text('Shivneri Agro'), findsOneWidget);

      // The whole point of the screen: say the invite went somewhere, and say
      // where. No password is shown because none exists — the recipient sets
      // their own from the mailed link.
      expect(find.text('INVITE SENT TO'), findsOneWidget);
      expect(find.text('owner@shivneriagro.in'), findsOneWidget);
    });

    testWidgets('an undelivered invite says so instead of claiming success', (
      tester,
    ) async {
      final state = await pumpAs(
        tester,
        'distributor@krishnaagri.in',
        'dDealerNew',
      );

      state
        ..setDdName('Shivneri Agro')
        ..setDdPlace('Junnar')
        ..setDdMobile('9860422317')
        ..setDdEmail('owner@shivneriagro.in');
      await state.saveDealer();

      // Stand in for the mail provider refusing the message after the account
      // was already created — the one path where the record exists but nobody
      // can get into it, since there is no password to fall back on.
      state.orgDoneSent = false;
      state.orgDoneNote = 'The mail provider rejected the message.';
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('EMAIL NOT DELIVERED'), findsOneWidget);
      expect(find.text('INVITE SENT TO'), findsNothing);
      // Points at the remedy that is actually reachable from here.
      expect(find.textContaining('Resend password link'), findsOneWidget);
    });
  });

  group('sale confirmation', () {
    testWidgets('warranty card reflects the stored sale', (tester) async {
      final state = await pumpScreen(tester, 'lSell1');

      state.setSSerial('06260130');
      await tester.pump(const Duration(milliseconds: 50));
      state.toSell2();
      state.setSName('Ramesh Kadam');
      state.setSMobile('9876543210');
      state.setSWarranty(6);
      state.toSell3();
      state.attachPhoto();
      await state.completeSale();
      // Screens cross-fade now, so step 1 — serial field and all — is still on
      // its way out until the transition finishes.
      await tester.pumpAndSettle();

      expect(state.screen, 'lSellDone');
      expect(find.text('Sale recorded'), findsOneWidget);
      expect(find.text('06260130'), findsOneWidget);
      expect(find.text('Ramesh Kadam'), findsOneWidget);
      expect(find.text('6 months'), findsOneWidget);
      expect(find.text(state.lastSale!.warrantyEndLabel), findsOneWidget);
    });
  });
}
