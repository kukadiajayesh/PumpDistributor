import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vedarya/router.dart';
import 'package:vedarya/state/app_state.dart';
import 'package:vedarya/theme/app_theme.dart';
import 'package:vedarya/widgets/debug_autofill_button.dart';

/// The autofill button is a debug-only convenience, but it has one way to fail
/// silently: filling the state without pushing the values into the screen's own
/// TextEditingControllers, leaving visibly blank fields that then save fine.
/// These tests assert the fields themselves show the generated values.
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
  // The button hugs the right of its row, so a tap on the middle of
  // [DebugAutofillButton] itself can miss it.
  final autofillButton = find.descendant(
    of: find.byType(DebugAutofillButton),
    matching: find.bySubtype<TextButton>(),
  );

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

  /// Compares what the text fields actually hold against the state, in order.
  /// `find.text` is no good here: the placeholders stay in the tree behind the
  /// entered text, and several samples reuse the placeholder wording.
  void expectFieldsFilled(WidgetTester tester, List<String> values) {
    final onScreen = tester
        .widgetList<TextField>(find.byType(TextField))
        .map((f) => f.controller?.text ?? '')
        .toList();

    expect(values.every((v) => v.isNotEmpty), isTrue);
    expect(onScreen, values);
  }

  testWidgets('autofill fills the new-distributor form', (tester) async {
    final s = await pumpScreen(tester, 'aDistNew');

    expect(find.byType(DebugAutofillButton), findsOneWidget);
    await tester.tap(autofillButton);
    await tester.pump();

    expectFieldsFilled(tester, [
      s.ndName,
      s.ndMobile,
      s.ndEmail,
      s.ndPlace,
      s.ndGst,
    ]);
    expect(AppState.isValidMobile(s.ndMobile), isTrue);
    expect(AppState.isValidEmail(s.ndEmail), isTrue);
    expect(s.ndGst.length, 15);
  });

  testWidgets('autofill fills the new-dealer form', (tester) async {
    final s = await pumpScreen(tester, 'dDealerNew');

    expect(find.byType(DebugAutofillButton), findsOneWidget);
    await tester.tap(autofillButton);
    await tester.pump();

    expectFieldsFilled(tester, [
      s.ddName,
      s.ddMobile,
      s.ddEmail,
      s.ddPlace,
      s.ddGst,
    ]);
    expect(AppState.isValidMobile(s.ddMobile), isTrue);
    expect(AppState.isValidEmail(s.ddEmail), isTrue);
  });
}
