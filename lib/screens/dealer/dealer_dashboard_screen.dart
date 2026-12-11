import 'package:flutter/material.dart';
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
                'DAMAGED UNITS TO HANDLE',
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
                    '${state.damagedHeld.length}',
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
                        '${state.damagedHeld.where((u) => !u.escalated).length} '
                        'to escalate · '
                        '${state.damagedHeld.where((u) => u.escalated).length} '
                        'escalated',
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
              Row(
                children: [
                  Expanded(
                    child: PrimaryPillButton(
                      label: 'Replace unit',
                      background: AppColors.goldFill,
                      foreground: AppColors.forest,
                      height: 44,
                      fontSize: 10,
                      onPressed: () => state.go('lRep1'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: () => state.go('lReturnNew'),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.4),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                        ),
                        child: Text(
                          'Escalate',
                          style: actionLabelStyle(size: 10),
                        ),
                      ),
                    ),
                  ),
                ],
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
                      index: 1,
                      child: TapScale(
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.gold,
                            borderRadius: BorderRadius.circular(AppRadii.md),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.gold.withValues(alpha: 0.28),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(AppRadii.md),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(AppRadii.md),
                              onTap: () => state.go('lSell1'),
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.18,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const AppIcon(
                                        AppIcons.plus,
                                        size: 24,
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Record a sale',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                          SizedBox(height: 3),
                                          Text(
                                            'Serial · farmer · warranty · invoice',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Color(0xCCFFFFFF),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const AppIcon(
                                      AppIcons.chevronRight,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    EntranceIn(
                      index: 2,
                      child: QuickActionGrid(
                        cards: [
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.search, size: 18),
                            iconColor: AppColors.gold,
                            iconBg: const Color(0x57F1B353),
                            title: 'Warranty check',
                            subtitle: 'For a walk-in farmer',
                            onTap: () => state.go('lLookup'),
                          ),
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
