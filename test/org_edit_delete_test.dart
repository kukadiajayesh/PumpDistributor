import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vedarya/models/organization.dart';
import 'package:vedarya/repositories/in_memory_pump_repository.dart';
import 'package:vedarya/repositories/pump_repository.dart';
import 'package:vedarya/router.dart';
import 'package:vedarya/state/app_state.dart';
import 'package:vedarya/theme/app_theme.dart';
import 'package:vedarya/widgets/org_manage_sheet.dart';

/// Editing an organization's contact details, and deleting one that nothing
/// references. The delete rule is the interesting half: the same emptiness
/// check exists in `delete_organization()` in supabase/schema.sql, and these
/// assert the in-memory implementation enforces it identically.
void main() {
  group('repository', () {
    late InMemoryPumpRepository repo;

    setUp(() => repo = InMemoryPumpRepository());

    test(
      'a working dealer has stock, sales and transfers against it',
      () async {
        final usage = await repo.organizationUsage(DemoOrgs.dealer);

        expect(usage.stock, greaterThan(0));
        expect(usage.sales, greaterThan(0));
        expect(usage.transfers, greaterThan(0));
        expect(usage.isEmpty, isFalse);
        expect(usage.blockers, isNotEmpty);
      },
    );

    test('the seeded empty dealer has nothing against it', () async {
      final usage = await repo.organizationUsage(DemoOrgs.dealerEmpty);

      expect(usage.isEmpty, isTrue);
      expect(usage.blockers, isEmpty);
    });

    test('a distributor is blocked by the dealers underneath it', () async {
      final usage = await repo.organizationUsage(DemoOrgs.distributor);

      expect(usage.dealers, greaterThan(0));
      expect(usage.blockers, contains(contains('underneath')));
    });

    test('update changes only the contact columns', () async {
      final before = (await repo.organization(DemoOrgs.dealer))!;

      final after = await repo.updateOrganization(
        orgId: DemoOrgs.dealer,
        place: 'Igatpuri, Nashik',
        mobile: '90000 12345',
        gst: '27AAAAA0000A1Z5',
      );

      expect(after.place, 'Igatpuri, Nashik');
      expect(after.mobile, '90000 12345');
      expect(after.gst, '27AAAAA0000A1Z5');

      // The identifying fields survive untouched.
      expect(after.id, before.id);
      expect(after.name, before.name);
      expect(after.role, before.role);
      expect(after.parentId, before.parentId);
      expect(after.email, before.email);
    });

    test(
      'an empty GST clears the column rather than storing a blank',
      () async {
        final after = await repo.updateOrganization(
          orgId: DemoOrgs.dealer,
          gst: '   ',
        );

        expect(after.gst, isNull);
      },
    );

    test('deleting a dealer that holds stock is refused', () async {
      await expectLater(
        repo.deleteOrganization(DemoOrgs.dealer),
        throwsA(
          isA<RepositoryException>().having(
            (e) => e.kind,
            'kind',
            RepoFailureKind.notEmpty,
          ),
        ),
      );

      expect(await repo.organization(DemoOrgs.dealer), isNotNull);
    });

    test('deleting a distributor with dealers under it is refused', () async {
      await expectLater(
        repo.deleteOrganization(DemoOrgs.distributor),
        throwsA(isA<RepositoryException>()),
      );
    });

    test('an empty dealer deletes and leaves the directory', () async {
      await repo.deleteOrganization(DemoOrgs.dealerEmpty);

      expect(await repo.organization(DemoOrgs.dealerEmpty), isNull);
      final directory = await repo.directory(OrgRole.dealer);
      expect(directory.map((d) => d.id), isNot(contains(DemoOrgs.dealerEmpty)));
    });

    test('a freshly created dealer can be deleted straight away', () async {
      final created = await repo.createOrganization(
        type: OrgRole.dealer,
        name: 'Temp Traders',
        place: 'Nashik',
        mobile: '9800012345',
        email: 'temp@traders.in',
      );

      expect((await repo.organizationUsage(created.org.id)).isEmpty, isTrue);
      await repo.deleteOrganization(created.org.id);
      expect(await repo.organization(created.org.id), isNull);
    });
  });

  group('sheet', () {
    Future<AppState> pumpScreen(WidgetTester tester, String screen) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final state = AppState()..screen = screen;
      addTearDown(state.dispose);

      await tester.pumpWidget(_Host(state: state));
      await tester.pump(const Duration(milliseconds: 50));
      return state;
    }

    testWidgets('tapping a dealer card opens the sheet', (tester) async {
      final s = await pumpScreen(tester, 'dDealers');

      expect(find.byType(OrgManageSheet), findsNothing);
      await tester.tap(find.text('Sai Pump Center'));
      await tester.pump();

      expect(s.manageOrg?.id, DemoOrgs.dealer);
      expect(find.byType(OrgManageSheet), findsOneWidget);

      // Seeded with the dealer's current details, ready to edit. Read from the
      // controllers rather than find.text: the placeholders are the same
      // strings, and they stay in the tree behind the entered values.
      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .map((f) => f.controller?.text)
          .toList();
      expect(fields, ['Sai Pump Center', '99700 12238', 'Sinnar', '']);
    });

    testWidgets('a dealer with stock cannot be deleted, and says why', (
      tester,
    ) async {
      final s = await pumpScreen(tester, 'dDealers');
      await tester.tap(find.text('Sai Pump Center'));
      // The sheet slides up, so it has to arrive before anything in it can be
      // aimed at — a tap dispatched mid-animation lands wherever it was.
      await tester.pumpAndSettle();

      expect(s.canDeleteManagedOrg, isFalse);
      expect(find.textContaining('cannot be deleted yet'), findsOneWidget);
      expect(find.textContaining('on hand'), findsOneWidget);

      await tester.tap(find.text('Delete dealer'), warnIfMissed: false);
      await tester.pump();

      // Still there, and the sheet stayed open.
      expect(await s.repository.organization(DemoOrgs.dealer), isNotNull);
      expect(s.manageOrg, isNotNull);
    });

    testWidgets('an empty dealer deletes and the list loses the row', (
      tester,
    ) async {
      final s = await pumpScreen(tester, 'dDealers');
      await tester.tap(find.text('Balaji Borewell'));
      await tester.pumpAndSettle();

      expect(s.canDeleteManagedOrg, isTrue);
      // The editable email field pushes the button below the fold.
      await tester.ensureVisible(find.text('Delete dealer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete dealer'));
      await tester.pump();
      // ...and it has to finish sliding back down before it is really gone.
      await tester.pumpAndSettle();

      expect(s.manageOrg, isNull);
      expect(find.byType(OrgManageSheet), findsNothing);
      expect(find.text('Balaji Borewell'), findsNothing);

      // Let the confirmation toast expire so teardown sees no pending timer.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('editing writes through and refreshes the row', (tester) async {
      final s = await pumpScreen(tester, 'dDealers');
      await tester.tap(find.text('Sai Pump Center'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Sinnar'),
        'Igatpuri',
      );
      await tester.tap(find.text('Save changes'));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(s.manageOrg, isNull);
      final dealer = await s.repository.organization(DemoOrgs.dealer);
      expect(dealer!.place, 'Igatpuri');
      expect(find.textContaining('Igatpuri'), findsOneWidget);

      // Let the confirmation toast expire so teardown sees no pending timer.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('an invalid mobile is refused and the sheet stays', (
      tester,
    ) async {
      final s = await pumpScreen(tester, 'dDealers');
      await tester.tap(find.text('Sai Pump Center'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, '99700 12238'),
        '123',
      );
      await tester.tap(find.text('Save changes'));
      await tester.pump();

      expect(s.manageOrg, isNotNull);
      expect(find.textContaining('10-digit'), findsOneWidget);
      final dealer = await s.repository.organization(DemoOrgs.dealer);
      expect(dealer!.mobile, '99700 12238');
    });

    testWidgets('system back closes the sheet, not the screen', (tester) async {
      final s = await pumpScreen(tester, 'dDealers');
      await tester.tap(find.text('Sai Pump Center'));
      await tester.pump();

      expect(s.handleSystemBack(), isTrue);
      expect(s.manageOrg, isNull);
      expect(s.screen, 'dDealers');
    });
  });
}

/// Mirrors `_AppRoot` in main.dart: rebuilds the router whenever the state
/// changes, which is what makes the sheet appear and disappear.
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
