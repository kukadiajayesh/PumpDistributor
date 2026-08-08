import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pump_warranty_app/models/profile_view.dart';
import 'package:pump_warranty_app/router.dart';
import 'package:pump_warranty_app/services/auth_service.dart';
import 'package:pump_warranty_app/state/app_state.dart';
import 'package:pump_warranty_app/theme/app_theme.dart';
import 'package:pump_warranty_app/widgets/common.dart';

/// The profile screen used to list rows that went nowhere and figures that
/// belonged on the dashboard. These cover what replaced them: a trimmed list
/// where every chevron leads somewhere, the network totals in their new home,
/// and the two editors plus the password change that the rows now open.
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

  Future<AppState> signedIn(String email) async {
    final state = AppState();
    addTearDown(state.dispose);
    state.setEmail(email);
    state.setPw(InMemoryAuthService.demoPassword);
    await state.doLogin();
    await state.bootstrap();
    return state;
  }

  Future<AppState> pumpAs(
    WidgetTester tester,
    String email,
    String screen,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final state = await signedIn(email);
    state.screen = screen;
    await tester.pumpWidget(_Host(state: state));
    await tester.pump(const Duration(milliseconds: 50));
    return state;
  }

  group('profile rows', () {
    test('no role still offers Language or Help & support', () async {
      for (final email in const [
        'admin@pumpco.in',
        'distributor@krishnaagri.in',
        'dealer@saipump.in',
      ]) {
        final names = (await signedIn(email)).profile.rows.map((r) => r.name);
        expect(names, isNot(contains('Language')), reason: email);
        expect(names, isNot(contains('Help & support')), reason: email);
      }
    });

    test('the signed-out placeholder carries no rows at all', () {
      expect(ProfileView.signedOut.rows, isEmpty);
    });

    test('admin network figures have left the settings list', () async {
      final names = (await signedIn(
        'admin@pumpco.in',
      )).profile.rows.map((r) => r.name).toList();

      expect(names, isNot(contains('Distributors')));
      expect(names, isNot(contains('Dealers')));
      expect(names, isNot(contains('Stock in network')));
      expect(names, [
        'Your name',
        'Company details',
        'Warranty policy',
        'Change password',
      ]);
    });

    test('a distributor keeps its own figures', () async {
      final names = (await signedIn(
        'distributor@krishnaagri.in',
      )).profile.rows.map((r) => r.name);

      expect(names, containsAll(['My dealers', 'My stock']));
    });

    test('every actionable row has an action and inert ones do not', () async {
      final rows = (await signedIn('admin@pumpco.in')).profile.rows;

      Iterable<ProfileRow> named(String n) => rows.where((r) => r.name == n);
      expect(named('Your name').single.action, ProfileAction.yourName);
      expect(
        named('Company details').single.action,
        ProfileAction.companyDetails,
      );
      expect(
        named('Change password').single.action,
        ProfileAction.changePassword,
      );
      // No editor behind it yet, so it must not offer one.
      expect(named('Warranty policy').single.action, isNull);
    });

    testWidgets('the version footer no longer names a platform', (
      tester,
    ) async {
      await pumpAs(tester, 'admin@pumpco.in', 'sysProfile');

      expect(find.text('VERSION 1.0.0'), findsOneWidget);
      expect(find.textContaining('ANDROID'), findsNothing);
    });
  });

  group('admin dashboard', () {
    testWidgets('carries the two network figures', (tester) async {
      final state = await pumpAs(tester, 'admin@pumpco.in', 'aDash');
      final m = state.metrics;

      // Scoped to the network section of the merged overview card: NETWORK
      // is also a bottom-nav tab label, so an unscoped finder would match
      // the chrome as well.
      Finder inStrip(String text) => find.descendant(
        of: find.byKey(const ValueKey('adminNetworkSection')),
        matching: find.text(text),
      );

      expect(inStrip('NETWORK'), findsOneWidget);
      expect(inStrip('DISTRIBUTORS'), findsOneWidget);
      expect(inStrip('DEALERS'), findsOneWidget);
      expect(inStrip('STOCK'), findsNothing);
      expect(inStrip('${m.distributorCount}'), findsWidgets);
    });

    testWidgets('tapping the strip opens the network directory', (
      tester,
    ) async {
      final state = await pumpAs(tester, 'admin@pumpco.in', 'aDash');

      await tester.tap(find.text('DISTRIBUTORS'));
      await tester.pump(const Duration(milliseconds: 50));

      expect(state.screen, 'aDist');
    });
  });

  group('change password', () {
    Future<AppState> opened() async {
      final state = await signedIn('admin@pumpco.in');
      state.openChangePassword();
      return state;
    }

    test('rejects a wrong current password', () async {
      final state = await opened();
      state.setCpCurrent('notmypassword');
      state.setCpNew('newpassword123');
      state.setCpConfirm('newpassword123');

      await state.submitChangePassword();

      expect(state.cpErr, 'Your current password is not right.');
      expect(state.accountSheet, AccountSheet.password);
    });

    test('rejects a new password under the minimum length', () async {
      final state = await opened();
      state.setCpCurrent(InMemoryAuthService.demoPassword);
      state.setCpNew('short');
      state.setCpConfirm('short');

      await state.submitChangePassword();

      expect(state.cpErr, contains('${AppState.minPasswordLength} characters'));
    });

    test('rejects a mismatched confirmation', () async {
      final state = await opened();
      state.setCpCurrent(InMemoryAuthService.demoPassword);
      state.setCpNew('newpassword123');
      state.setCpConfirm('newpassword124');

      await state.submitChangePassword();

      expect(state.cpErr, 'Both passwords must match.');
    });

    test('rejects reusing the current password', () async {
      final state = await opened();
      state.setCpCurrent(InMemoryAuthService.demoPassword);
      state.setCpNew(InMemoryAuthService.demoPassword);
      state.setCpConfirm(InMemoryAuthService.demoPassword);

      await state.submitChangePassword();

      expect(state.cpErr, 'That is already your password.');
    });

    test('a successful change is what sign-in then accepts', () async {
      final auth = InMemoryAuthService();
      final state = AppState(auth: auth);
      addTearDown(state.dispose);
      state.setEmail('admin@pumpco.in');
      state.setPw(InMemoryAuthService.demoPassword);
      await state.doLogin();

      state.openChangePassword();
      state.setCpCurrent(InMemoryAuthService.demoPassword);
      state.setCpNew('newpassword123');
      state.setCpConfirm('newpassword123');
      await state.submitChangePassword();

      expect(state.cpErr, isEmpty);
      expect(state.accountSheet, isNull);

      // The old one stops working and the new one starts — a change that only
      // reported success would pass every assertion above.
      await expectLater(
        auth.signIn(
          email: 'admin@pumpco.in',
          password: InMemoryAuthService.demoPassword,
        ),
        throwsA(isA<AuthFailure>()),
      );
      await expectLater(
        auth.signIn(email: 'admin@pumpco.in', password: 'newpassword123'),
        completes,
      );
    });
  });

  group('change password, driven through the UI', () {
    testWidgets('the row opens the sheet and the sheet does the work', (
      tester,
    ) async {
      final auth = InMemoryAuthService();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final state = AppState(auth: auth);
      addTearDown(state.dispose);
      state.setEmail('admin@pumpco.in');
      state.setPw(InMemoryAuthService.demoPassword);
      await state.doLogin();
      await state.bootstrap();
      state.screen = 'sysProfile';

      await tester.pumpWidget(_Host(state: state));
      await tester.pumpAndSettle();

      // Through the row, not by calling openChangePassword — the wiring from
      // the chevron to the sheet is half of what is being tested.
      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();
      expect(state.accountSheet, AccountSheet.password);

      // Fields are identified by their placeholders, in sheet order.
      await tester.enterText(
        find.widgetWithText(TextField, 'Your password now'),
        InMemoryAuthService.demoPassword,
      );
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'At least ${AppState.minPasswordLength} characters',
        ),
        'newpassword123',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Type it again'),
        'newpassword123',
      );
      await tester.pump();

      await tester.tap(
        find.widgetWithText(PrimaryPillButton, 'Change password'),
      );
      await tester.pumpAndSettle();

      expect(state.cpErr, isEmpty);
      expect(state.accountSheet, isNull);
      await expectLater(
        auth.signIn(email: 'admin@pumpco.in', password: 'newpassword123'),
        completes,
      );

      // The success toast holds a timer; let it expire or the binding reports
      // it as still pending once the tree is torn down.
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('renaming', () {
    test('a personal name replaces the org name in the header', () async {
      final state = await signedIn('admin@pumpco.in');
      // Falls back to the organization until a person's name is set.
      expect(state.profile.name, 'Sai Pumps Manufacturing');

      state.openEditName();
      state.setAnName('Harvi Kukadia');
      await state.saveDisplayName();

      expect(state.anErr, isEmpty);
      expect(state.profile.name, 'Harvi Kukadia');
      expect(state.accountSheet, isNull);
      // The company keeps its own name.
      final company = state.profile.rows.firstWhere(
        (r) => r.name == 'Company details',
      );
      expect(company.value, 'Sai Pumps Manufacturing');
    });

    test('an empty personal name is refused', () async {
      final state = await signedIn('admin@pumpco.in');
      state.openEditName();
      state.setAnName('   ');

      await state.saveDisplayName();

      expect(state.anErr, 'Enter your name.');
    });

    test('the company name change reaches the repository', () async {
      final state = await signedIn('admin@pumpco.in');
      state.openEditCompany();
      state.setAcName('Vedarya Pumps Ltd');

      await state.saveCompanyName();

      expect(state.acErr, isEmpty);
      expect(state.myOrg?.name, 'Vedarya Pumps Ltd');
      expect(state.accountSheet, isNull);

      final stored = await state.repository.organization(state.orgId);
      expect(stored?.name, 'Vedarya Pumps Ltd');
      // With no personal name set, the header follows the company.
      expect(state.profile.name, 'Vedarya Pumps Ltd');
    });

    test('a renamed org re-derives its avatar initials', () async {
      final state = await signedIn('admin@pumpco.in');
      state.openEditCompany();
      state.setAcName('Vedarya Pumps Ltd');
      await state.saveCompanyName();

      expect(state.myOrg?.badgeInitials, 'VP');
    });
  });

  group('account sheets', () {
    test('only one is ever open, and closing clears the fields', () async {
      final state = await signedIn('admin@pumpco.in');

      state.openEditName();
      expect(state.accountSheet, AccountSheet.name);
      state.openChangePassword();
      expect(state.accountSheet, AccountSheet.password);

      state.setCpCurrent('something');
      state.closeAccountSheet();

      expect(state.accountSheet, isNull);
      expect(state.cpCurrent, isEmpty);
    });

    testWidgets('a system back press dismisses the sheet, not the screen', (
      tester,
    ) async {
      final state = await pumpAs(tester, 'admin@pumpco.in', 'sysProfile');
      state.openChangePassword();
      await tester.pump(const Duration(milliseconds: 50));

      expect(state.handleSystemBack(), isTrue);
      expect(state.accountSheet, isNull);
      expect(state.screen, 'sysProfile');
    });
  });
}
