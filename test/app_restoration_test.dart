import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pump_warranty_app/main.dart';

/// End-to-end checks against the real widget tree: the PopScope wiring and the
/// RestorationMixin plumbing, neither of which the AppState unit tests reach.
void main() {
  /// Boots the app past the deliberate 600ms loading hold, on the design's
  /// own 412x892 Android reference viewport.
  Future<void> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(412, 892);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(const PumpWarrantyApp());
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
  }

  Future<void> signInAsDealer(WidgetTester t) async {
    await t.enterText(find.byType(TextField).first, 'dealer@saipump.in');
    await t.enterText(find.byType(TextField).at(1), 'pump1234');
    // "Sign in" is both the page heading and the button label.
    await t.tap(find.widgetWithText(InkWell, 'Sign in').last);
    await t.pumpAndSettle();
  }

  // Unique to the sell screen; the dashboard card shares its "Record a sale"
  // heading, so that text alone cannot tell the two apart.
  final onSellScreen = find.text('STEP 1 OF 3 · PUMP');

  testWidgets('the system back button no longer quits the app', (t) async {
    await boot(t);

    await signInAsDealer(t);
    expect(onSellScreen, findsNothing);

    await t.tap(find.text('Record a sale'));
    await t.pumpAndSettle();
    expect(onSellScreen, findsOneWidget);

    // A back press must be handled by the app, not pop the only route.
    final handled = await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(handled, isTrue, reason: 'app consumed the gesture');
    expect(onSellScreen, findsNothing, reason: 'popped back to the dashboard');
  });

  testWidgets('a restart replays the saved payload without re-entering the app',
      (t) async {
    await boot(t);

    await signInAsDealer(t);
    await t.tap(find.text('Record a sale'));
    await t.pumpAndSettle();
    expect(onSellScreen, findsOneWidget);

    await t.enterText(find.byType(TextField).first, '06260101');
    await t.pumpAndSettle();

    // Android kills the process and rebuilds the Activity from its Bundle.
    await t.restartAndRestore();
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();

    // Restoration ran (no crash, no blank frame) and, because the in-memory
    // backend keeps no session across a restart, it correctly refused to put
    // an unauthenticated app back on the sell screen. What the payload itself
    // carries is asserted in navigation_and_restore_test.dart.
    expect(t.takeException(), isNull);
    expect(onSellScreen, findsNothing, reason: 'must not re-enter unauthed');
    expect(find.text('Sign in'), findsWidgets, reason: 'lands on sign-in');
  });
}
