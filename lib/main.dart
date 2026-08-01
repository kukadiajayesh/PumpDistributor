import 'package:flutter/material.dart';
import 'router.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'screens/system/loading_screen.dart';

void main() {
  runApp(const PumpWarrantyApp());
}

class PumpWarrantyApp extends StatelessWidget {
  const PumpWarrantyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pump Warranty',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const _PhoneFrame(child: _AppRoot()),
    );
  }
}

/// Keeps the app at a phone-like width on desktop/web windows so this
/// Android-shaped design (412x892 reference) still reads correctly there.
class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.outerBackground,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: child,
        ),
      ),
    );
  }
}

class _AppRoot extends StatefulWidget {
  const _AppRoot();

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  final AppState _state = AppState();
  bool _booting = true;

  @override
  void initState() {
    super.initState();
    // Brief loading skeleton on cold start — the one authentic place this
    // screen belongs, per the source design's own description of it.
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _booting = false);
    });
    _state.addListener(_onStateChanged);
  }

  void _onStateChanged() => setState(() {});

  @override
  void dispose() {
    _state.removeListener(_onStateChanged);
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_booting) return const LoadingScreen();
    return AppRouter(state: _state);
  }
}
