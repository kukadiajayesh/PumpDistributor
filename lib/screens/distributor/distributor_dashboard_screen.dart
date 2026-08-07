import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';

class DistributorDashboardScreen extends StatelessWidget {
  const DistributorDashboardScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final metrics = state.metrics;
    final topDealers = state.dealers.take(3).toList();
    return Column(
      children: [
        BrandHeader(
          eyebrow: 'Distributor · ${state.orgId}',
          title: state.myOrg?.name ?? state.user?.orgName ?? 'Distributor',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleIconButton(
                icon: const AppIcon(AppIcons.bell, size: 19),
                onTap: () => state.go('dNotif'),
                background: Colors.white.withValues(alpha: 0.08),
                foreground: Colors.white,
                border: Colors.white.withValues(alpha: 0.25),
                size: 40,
                badge: state.hasUnreadNotifications,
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
                    Text(
                      '${metrics.incomingCount}',
                      style: const TextStyle(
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
                          metrics.incomingSummary,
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
                  background: AppColors.goldFill,
                  foreground: AppColors.forest,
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
                  // Reveals top to bottom on arrival, in the order the screen
                  // wants to be read.
                  EntranceIn(
                    child: Row(
                      children: [
                        StatCard(
                          label: 'Sales this month',
                          value: '${metrics.salesThisMonth}',
                          delta: metrics.salesDeltaLabel,
                        ),
                        const SizedBox(width: 12),
                        StatCard(
                          label: 'My stock',
                          value: '${metrics.stockOnHand}',
                          delta: 'unallocated units',
                          deltaColor: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  EntranceIn(
                    index: 1,
                    child: Container(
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
                            child: Text(
                              '${metrics.pendingReturns}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '${metrics.pendingReturns} damaged unit'
                              '${metrics.pendingReturns == 1 ? '' : 's'} from your '
                              'dealers are with Admin for approval.',
                              style: const TextStyle(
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
                  ),
                  const SizedBox(height: 22),
                  const EntranceIn(
                    index: 2,
                    child: Text(
                      'Quick actions',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  EntranceIn(
                    index: 3,
                    child: QuickActionGrid(
                      cards: [
                        QuickActionCard(
                          icon: const AppIcon(AppIcons.send, size: 18),
                          iconColor: AppColors.gold,
                          iconBg: AppColors.gold.withValues(alpha: 0.12),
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
                  ),
                  const SizedBox(height: 22),
                  EntranceIn(
                    index: 4,
                    child: Row(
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
                          child: Text(
                            'SEE ALL ${metrics.dealerCount}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                              color: AppColors.gold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < topDealers.length; i++)
                          EntranceIn(
                            index: 5 + i,
                            offset: 8,
                            child: CardListRow(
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
                                          '${topDealers[i].place} · '
                                          '${topDealers[i].stockCount} in stock',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${topDealers[i].soldCount} sold',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.forest,
                                    ),
                                  ),
                                ],
                              ),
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
