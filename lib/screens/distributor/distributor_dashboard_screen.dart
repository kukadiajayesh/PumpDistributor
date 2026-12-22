import 'package:flutter/material.dart';
import '../../widgets/bottom_nav.dart' show kNavNotchDepth;
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';

class DistributorDashboardScreen extends StatelessWidget
    with PinnedHeaderScreen {
  const DistributorDashboardScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final metrics = state.metrics;
    final topDealers = state.dealers.take(3).toList();
    return ScreenFrame(
      header: BrandHeader(
        eyebrow: 'Distributor',
        title: state.myOrg?.name ?? state.user?.orgName ?? 'Distributor',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleIconButton(
              icon: const AppIcon(AppIcons.bell, size: 19),
              label: state.hasUnreadNotifications
                  ? 'Notifications, new'
                  : 'Notifications',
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
              imagePath: state.myOrg?.avatarPath,
              onTap: () => state.go('sysProfile'),
            ),
          ],
        ),
        child:
            state.damagedHeld.isNotEmpty ||
                state.faultyOwed.any((o) => o.owed > 0)
            ? FaultyUnitsCard(state: state)
            : null,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + kNavNotchDepth),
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
                            value: thousands(metrics.salesThisMonth),
                            delta: metrics.salesDeltaLabel,
                          ),
                          const SizedBox(width: 12),
                          StatCard(
                            label: 'My stock',
                            value: thousands(metrics.stockOnHand),
                            delta: 'unallocated units',
                            deltaColor: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const EntranceIn(
                      index: 1,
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
                      index: 2,
                      child: QuickActionGrid(
                        cards: [
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.send, size: 18),
                            iconColor: AppColors.gold,
                            iconBg: AppColors.gold.withValues(alpha: 0.12),
                            title: 'Send to dealer',
                            subtitle: 'Serial range from my stock',
                            onTap: state.startNewTransfer,
                          ),
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.plus, size: 18),
                            iconColor: AppColors.green,
                            iconBg: AppColors.green.withValues(alpha: 0.16),
                            title: 'Add dealer',
                            subtitle: 'GST optional',
                            onTap: () => state.go('dDealerNew'),
                          ),
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.inbox, size: 18),
                            iconColor: AppColors.forest,
                            iconBg: AppColors.forest.withValues(alpha: 0.1),
                            title: 'Incoming stock',
                            subtitle: 'What Admin has sent you',
                            onTap: () => state.go('dIncoming'),
                          ),
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.search, size: 18),
                            iconColor: AppColors.gold,
                            iconBg: const Color(0x57F1B353),
                            title: 'Warranty check',
                            subtitle: 'Cover on any serial',
                            onTap: () => state.go('dLookup'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    EntranceIn(
                      index: 3,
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
                            // Zeroed so the label sits flush with the page's
                            // right margin, matching the cards above it —
                            // TextButton's default padding otherwise inset it.
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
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
                    const SizedBox(height: 10),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (var i = 0; i < topDealers.length; i++)
                            EntranceIn(
                              index: 4 + i,
                              offset: 8,
                              child: CardListRow(
                                showDivider: i != topDealers.length - 1,
                                child: Row(
                                  children: [
                                    InitialsBadge(
                                      text: topDealers[i].initials,
                                      imagePath: topDealers[i].avatarPath,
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
      ),
    );
  }
}

/// Faulty units on the distributor's hands (to return to Admin) and
/// replacements it still owes its dealers. Sits in the dashboard header.
class FaultyUnitsCard extends StatelessWidget {
  const FaultyUnitsCard({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final held = state.damagedHeld.length;
    final owed = state.faultyOwed.fold<int>(0, (sum, o) => sum + o.owed);
    final waiting = owed > 0 && !state.canSendReplacementsNow;
    return Container(
      width: double.infinity,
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
            'FAULTY UNITS',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.3,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              if (held > 0) '$held to return to Admin',
              if (owed > 0) '$owed owed to dealers',
            ].join(' · '),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          if (waiting) ...[
            const SizedBox(height: 4),
            Text(
              'Waiting for Admin replacements',
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
          ],
          if (held > 0 || state.canSendReplacementsNow) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (held > 0)
                  Expanded(
                    child: PrimaryPillButton(
                      label: 'Return to Admin',
                      background: AppColors.goldFill,
                      foreground: AppColors.forest,
                      height: 42,
                      fontSize: 10,
                      onPressed: () => state.go('dReturnNew'),
                    ),
                  ),
                if (held > 0 && state.canSendReplacementsNow)
                  const SizedBox(width: 10),
                if (state.canSendReplacementsNow)
                  Expanded(
                    child: OutlinePillButton(
                      label: 'Send replacements',
                      foreground: Colors.white,
                      borderColor: Colors.white.withValues(alpha: 0.4),
                      height: 42,
                      fontSize: 10,
                      onPressed: state.sendOwedReplacements,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
