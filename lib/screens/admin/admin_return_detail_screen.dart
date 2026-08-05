import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class AdminReturnDetailScreen extends StatelessWidget {
  const AdminReturnDetailScreen({super.key, required this.state});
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
                    onTap: () => state.go('aReturns'),
                    background: Colors.white.withValues(alpha: 0.08),
                    foreground: Colors.white,
                    border: Colors.white.withValues(alpha: 0.25),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'RTN-0042',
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
                '06251884',
                style: monoStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'V4 · 1.5 HP · 12 stage\nSold Mar 14, 2026 · warranty to Mar 14, 2027',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.78),
                  height: 1.5,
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
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel('Reported fault'),
                        const SizedBox(height: 7),
                        const Text(
                          'Motor winding burnt within warranty. Farmer reports pump stopped after 3 weeks of use.',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textPrimary,
                            height: 1.5,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Divider(height: 1),
                        ),
                        _kv('Escalated by', 'Sai Pump Center · DLR-108'),
                        const SizedBox(height: 9),
                        _kv('Under distributor', 'Krishna Agri · DST-014'),
                        const SizedBox(height: 9),
                        _kv('Farmer', 'Ramesh Patil · 98604 22317'),
                        const SizedBox(height: 9),
                        _kv('Replaced with', '06260031', mono: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel('Original invoice'),
                        const SizedBox(height: 10),
                        Container(
                          height: 120,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F0F4),
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                          ),
                          child: Text(
                            'invoice-06251884.pdf',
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
                  if (state.returnResolved) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.green.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadii.md),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                              color: AppColors.green,
                              shape: BoxShape.circle,
                            ),
                            child: const AppIcon(
                              AppIcons.check,
                              size: 13,
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Accepted. Credit note issued to Krishna Agri Distributors.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.greenDark,
                                fontWeight: FontWeight.w600,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinePillButton(
                          label: 'Reject',
                          foreground: AppColors.red,
                          height: 50,
                          onPressed: state.rejectReturn,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: PrimaryPillButton(
                          label: 'Accept return',
                          height: 50,
                          onPressed: state.acceptReturn,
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

  Widget _kv(String k, String v, {bool mono = false}) {
    return KeyValueRow(
      label: k,
      value: v,
      mono: mono,
      valueWeight: FontWeight.w600,
    );
  }
}
