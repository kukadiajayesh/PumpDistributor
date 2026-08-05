import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class DealerSaleDetailScreen extends StatelessWidget {
  const DealerSaleDetailScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.navy,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleIconButton(
                    icon: const AppIcon(AppIcons.arrowLeft, size: 20),
                    onTap: state.back,
                    background: Colors.white.withValues(alpha: 0.08),
                    foreground: Colors.white,
                    border: Colors.white.withValues(alpha: 0.25),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'Sale · SL-4412',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.3,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '06260014',
                style: monoStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'V4 · 1.5 HP · 12 stage',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.green.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: AppColors.green,
                            shape: BoxShape.circle,
                          ),
                          child: const AppIcon(
                            AppIcons.check,
                            size: 16,
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              EyebrowLabel(
                                'Warranty active',
                                color: AppColors.greenDark,
                              ),
                              SizedBox(height: 3),
                              Text(
                                '12 months · ends Jul 12, 2027',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.greenDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel('Farmer'),
                        const SizedBox(height: 9),
                        _kv('Name', 'Ramesh Patil'),
                        const SizedBox(height: 8),
                        _kv('Mobile', '98604 22317'),
                        const SizedBox(height: 8),
                        _kv('Sold on', 'Jul 12, 2026'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel('Invoice'),
                        const SizedBox(height: 10),
                        Container(
                          height: 130,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F0F4),
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                          ),
                          child: Text(
                            'invoice-06260014.jpg',
                            style: monoStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF8B8B8B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinePillButton(
                          label: 'Replace unit',
                          height: 50,
                          onPressed: () => state.go('lRep1'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinePillButton(
                          label: 'Escalate',
                          foreground: AppColors.red,
                          height: 50,
                          onPressed: () => state.go('lReturnNew'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) {
    return KeyValueRow(label: k, value: v, fontSize: 13);
  }
}
