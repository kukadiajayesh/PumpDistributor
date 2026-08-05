import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../data/mock_data.dart';

class AdminDistributorDetailScreen extends StatelessWidget {
  const AdminDistributorDetailScreen({super.key, required this.state});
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
                    onTap: () => state.go('aDist'),
                    background: Colors.white.withValues(alpha: 0.08),
                    foreground: Colors.white,
                    border: Colors.white.withValues(alpha: 0.25),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'DST-014',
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
              const Text(
                'Krishna Agri Distributors',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Nashik, Maharashtra · 98220 41185\nGST 27AABCK1234M1Z5',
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
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      _StatBlock(value: '340', label: 'IN STOCK'),
                      SizedBox(width: 12),
                      _StatBlock(value: '12', label: 'DEALERS'),
                      SizedBox(width: 12),
                      _StatBlock(value: '286', label: 'SOLD'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Serial ranges held',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < kDistRanges.length; i++)
                          CardListRow(
                            showDivider: i != kDistRanges.length - 1,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    kDistRanges[i].range,
                                    style: monoStyle(fontSize: 13),
                                  ),
                                ),
                                Text(
                                  kDistRanges[i].note,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryPillButton(
                          label: 'Transfer stock',
                          height: 48,
                          onPressed: () => state.go('aTransferNew'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Deactivate distributor — inert in the prototype too.
                      CircleIconButton(
                        icon: const AppIcon(AppIcons.ban, size: 20),
                        onTap: () {},
                        size: 48,
                        background: Colors.white,
                        foreground: AppColors.red,
                        border: AppColors.border,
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
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
