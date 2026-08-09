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
      color: AppColors.forest,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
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
                'Sale recorded',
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
                'Warranty is now active and visible to your distributor and Admin.',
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
                    const EyebrowLabel('Warranty card'),
                    const SizedBox(height: 8),
                    Text(
                      s.saleSerialShown,
                      style: monoStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppColors.forest,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1),
                    ),
                    _kv('Farmer', s.saleFarmerShown),
                    const SizedBox(height: 9),
                    _kv('Mobile', s.saleMobileShown),
                    const SizedBox(height: 9),
                    _kv('Cover', '${s.saleMonthsShown} months'),
                    const SizedBox(height: 9),
                    _kv(
                      'Valid until',
                      s.saleWarrantyEndShown,
                      valueColor: AppColors.green,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              PrimaryPillButton(
                label: 'Record another sale',
                background: AppColors.goldFill,
                foreground: AppColors.forest,
                onPressed: s.startNewSale,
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
