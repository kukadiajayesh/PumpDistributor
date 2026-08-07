import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pump_warranty_app/router.dart';
import 'package:pump_warranty_app/state/app_state.dart';
import 'package:pump_warranty_app/theme/app_theme.dart';

/// The status/navigation bar icon colour is a single global setting, so a
/// screen that declares nothing keeps whatever the previous one asked for.
/// Sign-in is dark green and needs white icons; every screen after it is
/// light and needs black ones, or the clock and battery vanish into the
/// background.
void main() {
  const size = Size(412, 892);

  Future<SystemUiOverlayStyle> styleFor(WidgetTester tester, String id) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final state = AppState();
    state.screen = id;
    state.role = AppState.sectionRole(id) ?? 'dealer';

    await tester.pumpWidget(
      MaterialApp(theme: buildAppTheme(), home: AppRouter(state: state)),
    );
    await tester.pump(const Duration(milliseconds: 50));

    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
    );
    return region.value;
  }

  testWidgets('sign-in asks for light status bar icons', (tester) async {
    final style = await styleFor(tester, 'login');
    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.systemNavigationBarIconBrightness, Brightness.light);
    // iOS reads the inverse field.
    expect(style.statusBarBrightness, Brightness.dark);
  });

  testWidgets('every other screen asks for dark status bar icons', (
    tester,
  ) async {
    // One tabbed screen and one pushed screen per role, plus the auth screens
    // that share sign-in's flow but not its dark background.
    const lightScreens = [
      'forgot',
      'sent',
      'setPw',
      'aDash',
      'aDistNew',
      'aLookup',
      'dDash',
      'dDealerNew',
      'lDash',
      'lLookup',
      'sysProfile',
    ];

    for (final id in lightScreens) {
      final style = await styleFor(tester, id);
      expect(
        style.statusBarIconBrightness,
        Brightness.dark,
        reason: '$id should have black status bar icons',
      );
      expect(
        style.statusBarBrightness,
        Brightness.light,
        reason: '$id should have black status bar icons on iOS',
      );
      expect(
        style.systemNavigationBarIconBrightness,
        Brightness.dark,
        reason: '$id should have black gesture bar icons',
      );
    }
  });

  testWidgets('the gesture bar matches whatever paints behind it', (
    tester,
  ) async {
    // Tabbed screen: the white tab bar runs under the gesture area.
    expect(
      (await styleFor(tester, 'aDash')).systemNavigationBarColor,
      Colors.white,
    );
    // No tab bar: the scaffold background is what shows through.
    expect(
      (await styleFor(tester, 'aDistNew')).systemNavigationBarColor,
      AppColors.pageBackground,
    );
  });
}
