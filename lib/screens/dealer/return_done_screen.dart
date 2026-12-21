import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Confirmation after faulty units are returned up the chain — a dealer to its
/// distributor, a distributor to Admin.
class ReturnDoneScreen extends StatelessWidget {
  const ReturnDoneScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final serials = s.retDoneSerials;
    final count = serials.length;
    return Container(
      color: AppColors.forest,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const AppIcon(
                  AppIcons.check,
                  size: 46,
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Return submitted',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$count faulty ${count == 1 ? 'unit has' : 'units have'} '
                'been sent back to ${s.retDoneTo}.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.78),
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const EyebrowLabel('Returned units'),
                    const SizedBox(height: 10),
                    for (final serial in serials)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          serial,
                          style: monoStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.red,
                          ),
                        ),
                      ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1),
                    ),
                    KeyValueRow(label: 'Sent to', value: s.retDoneTo),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              PrimaryPillButton(
                label: 'Back to home',
                background: AppColors.goldFill,
                foreground: AppColors.forest,
                onPressed: () => s.go(s.homeScreen, asRoot: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
