import 'package:flutter/material.dart';
import '../../widgets/bottom_nav.dart' show kNavNotchDepth;
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../theme/status_styles.dart';

class DealerDashboardScreen extends StatelessWidget with PinnedHeaderScreen {
  const DealerDashboardScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final metrics = state.metrics;
    final topSales = state.mySales.take(3).toList();
    return ScreenFrame(
      header: BrandHeader(
        eyebrow: 'Dealer',
        title: state.myOrg?.name ?? state.user?.orgName ?? 'Dealer',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleIconButton(
              icon: const AppIcon(AppIcons.bell, size: 19),
              label: state.hasUnreadNotifications
                  ? 'Notifications, new'
                  : 'Notifications',
              onTap: () => state.go('lNotif'),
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
                'WARRANTY CHECK',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.3,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'A farmer walks in with a pump? Type the serial to see if it is '
                'still covered.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 14),
              PrimaryPillButton(
                label: 'Check warranty',
                background: AppColors.goldFill,
                foreground: AppColors.forest,
                height: 44,
                fontSize: 10,
                onPressed: () => state.go('lLookup'),
              ),
            ],
          ),
        ),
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
                            value: '${metrics.salesThisMonth}',
                            delta: metrics.salesDeltaLabel,
                          ),
                          const SizedBox(width: 12),
                          StatCard(
                            label: 'Stock on hand',
                            value: '${state.stockCount}',
                            delta: 'ready to sell',
                            deltaColor: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    EntranceIn(
                      index: 2,
                      child: QuickActionGrid(
                        cards: [
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.package, size: 18),
                            iconColor: AppColors.gold,
                            iconBg: AppColors.gold.withValues(alpha: 0.12),
                            title: 'My stock',
                            subtitle: '${state.stockCount} serials',
                            onTap: () => state.go('lStock'),
                          ),
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.inbox, size: 18),
                            iconColor: AppColors.gold,
                            iconBg: AppColors.gold.withValues(alpha: 0.12),
                            title: 'Incoming stock',
                            subtitle: 'What your distributor sent',
                            onTap: () => state.go('lIncoming'),
                          ),
                        ],
                      ),
                    ),
                    if (state.faultyPending.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      EntranceIn(
                        index: 3,
                        child: _ReplacedFromStockCard(state: state),
                      ),
                    ],
                    const SizedBox(height: 22),
                    EntranceIn(
                      index: 3,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Recent sales',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          TextButton(
                            onPressed: () => state.go('lSales'),
                            // Zeroed so the label sits flush with the page's
                            // right margin, matching the cards above it —
                            // TextButton's default padding otherwise inset it.
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'SEE ALL',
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
                    if (topSales.isEmpty)
                      const EntranceIn(
                        index: 4,
                        child: EmptyState(
                          icon: AppIcons.receipt,
                          title: 'No sales yet',
                          body:
                              'Record your first sale and it will show up here.',
                        ),
                      )
                    else
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < topSales.length; i++)
                              EntranceIn(
                                index: 4 + i,
                                offset: 8,
                                child: CardListRow(
                                  showDivider: i != topSales.length - 1,
                                  onTap: () => state.openSale(topSales[i]),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              topSales[i].serial,
                                              style: monoStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.forest,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${topSales[i].farmerName} · '
                                              '${topSales[i].soldOnLabel}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      StatusPill(
                                        label:
                                            '${topSales[i].warrantyMonths} MONTHS',
                                        tint: warrantyTint(
                                          topSales[i].warrantyMonths,
                                        ).tint,
                                        color: warrantyTint(
                                          topSales[i].warrantyMonths,
                                        ).color,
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

/// Warranty swaps come out of the dealer's own stock, so each one leaves it a
/// unit short until its distributor sends a replacement back.
class _ReplacedFromStockCard extends StatelessWidget {
  const _ReplacedFromStockCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final pending = state.pendingReplacementTotal;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowLabel('Swapped from your stock'),
                const SizedBox(height: 6),
                Text(
                  pending > 0 ? 'Need items from distributor' : 'All replaced',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: pending > 0
                        ? AppColors.orangeDark
                        : AppColors.greenDark,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$pending',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: pending > 0 ? AppColors.orangeDark : AppColors.greenDark,
            ),
          ),
        ],
      ),
    );
  }
}
