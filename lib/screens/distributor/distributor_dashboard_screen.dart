import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../data/mock_data.dart';

class DistributorDashboardScreen extends StatelessWidget {
  const DistributorDashboardScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final topDealers = kDealers.take(3).toList();
    return Column(
      children: [
        NavyHeader(
          eyebrow: 'Distributor · DST-014',
          title: 'Krishna Agri',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleIconButton(
                icon: const AppIcon(AppIcons.bell, size: 19),
                onTap: () => state.go('lNotif'),
                background: Colors.white.withValues(alpha: 0.08),
                foreground: Colors.white,
                border: Colors.white.withValues(alpha: 0.25),
                size: 40,
                badge: true,
              ),
              const SizedBox(width: 10),
              HeaderAvatarButton(
                initials: state.profile.initials,
                onTap: () => state.go('sysProfile'),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'INCOMING TRANSFERS TO CONFIRM',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      '2',
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Text(
                          '250 units in transit from Admin',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                PrimaryPillButton(
                  label: 'Confirm deliveries',
                  background: Colors.white,
                  foreground: AppColors.navy,
                  height: 44,
                  fontSize: 11,
                  onPressed: () => state.go('dIncoming'),
                ),
              ],
            ),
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
                      StatCard(
                        label: 'Sales this month',
                        value: '186',
                        delta: '▲ 8% vs June',
                      ),
                      SizedBox(width: 12),
                      StatCard(
                        label: 'My stock',
                        value: '340',
                        delta: 'unallocated units',
                        deltaColor: AppColors.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.orange.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(
                            color: AppColors.orange,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            '3',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            '3 damaged units from your dealers are with Admin for approval.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.orangeDark,
                              fontWeight: FontWeight.w600,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Quick actions',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  QuickActionGrid(
                    cards: [
                      QuickActionCard(
                        icon: const AppIcon(AppIcons.send, size: 18),
                        iconColor: AppColors.cerulean,
                        iconBg: AppColors.cerulean.withValues(alpha: 0.12),
                        title: 'Send to dealer',
                        subtitle: 'Serial range from my stock',
                        onTap: () => state.go('dTransferNew'),
                      ),
                      QuickActionCard(
                        icon: const AppIcon(AppIcons.plus, size: 18),
                        iconColor: AppColors.green,
                        iconBg: AppColors.green.withValues(alpha: 0.16),
                        title: 'Add dealer',
                        subtitle: 'GST optional',
                        onTap: () => state.go('dDealerNew'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'My dealers',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      TextButton(
                        onPressed: () => state.go('dDealers'),
                        child: const Text(
                          'SEE ALL 12',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: AppColors.cerulean,
                          ),
                        ),
                      ),
                    ],
                  ),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < topDealers.length; i++)
                          CardListRow(
                            showDivider: i != topDealers.length - 1,
                            child: Row(
                              children: [
                                InitialsBadge(
                                  text: topDealers[i].initials,
                                  size: 34,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        topDealers[i].name,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${topDealers[i].place} · ${topDealers[i].stock} in stock',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${topDealers[i].sales} sold',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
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
