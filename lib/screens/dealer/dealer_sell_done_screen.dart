import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class DealerSellDoneScreen extends StatelessWidget {
  const DealerSellDoneScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return Container(
      color: AppColors.navy,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const AppIcon(
                  AppIcons.check,
                  size: 30,
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Sale recorded',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Warranty is now active and visible to your distributor and Admin.',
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
                    const EyebrowLabel('Warranty card'),
                    const SizedBox(height: 8),
                    Text(
                      s.sSerialShown,
                      style: monoStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1),
                    ),
                    _kv('Farmer', s.sNameShown),
                    const SizedBox(height: 9),
                    _kv('Mobile', s.sMobileShown),
                    const SizedBox(height: 9),
                    _kv('Cover', '${s.sWarranty} months'),
                    const SizedBox(height: 9),
                    _kv('Valid until', s.sEnd, valueColor: AppColors.green),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              PrimaryPillButton(
                label: 'Record another sale',
                background: Colors.white,
                foreground: AppColors.navy,
                onPressed: () => s.go('lSell1'),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: () => s.go('lDash'),
                  child: Text(
                    'Back to home',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v, {Color valueColor = AppColors.textPrimary}) {
    return KeyValueRow(label: k, value: v, valueColor: valueColor);
  }
}
