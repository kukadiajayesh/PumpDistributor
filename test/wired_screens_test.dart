import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pump_warranty_app/router.dart';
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

  group('dealer stock screen', () {
    testWidgets('shows the count and range from the repository', (tester) async {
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
      await tester.pump(const Duration(milliseconds: 50));

      expect(state.screen, 'lSellDone');
      expect(find.text('Sale recorded'), findsOneWidget);
      expect(find.text('06260130'), findsOneWidget);
      expect(find.text('Ramesh Kadam'), findsOneWidget);
      expect(find.text('6 months'), findsOneWidget);
      expect(find.text(state.lastSale!.warrantyEndLabel), findsOneWidget);
    });
  });
}
