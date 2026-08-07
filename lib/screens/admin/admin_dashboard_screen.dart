import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../theme/status_styles.dart';
import '../../models/transfer.dart';
import '../../util/format.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final metrics = state.metrics;
    final topTransfers = state.transfers.take(3).toList();
    return Column(
      children: [
        BrandHeader(
          eyebrow: 'Admin',
          title: 'Network overview',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleIconButton(
                icon: const AppIcon(AppIcons.bell, size: 19),
                onTap: () => state.go('aNotif'),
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
                  'DAMAGED UNITS AWAITING YOUR ACTION',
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
                      '${metrics.pendingReturns}',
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
                          metrics.returnsSummary,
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
                  label: 'Review returns queue',
                  background: AppColors.goldFill,
                  foreground: AppColors.forest,
                  height: 44,
                  fontSize: 11,
                  onPressed: () => state.go('aReturns'),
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
                  // The dashboard reveals itself top to bottom on arrival:
                  // figures first, then what to do about them, then the log.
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
                          label: 'Stock in network',
                          value: thousands(metrics.networkStock),
                          delta:
                              'across ${metrics.distributorCount} distributors',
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
                          title: 'New transfer',
                          subtitle: 'Serial range to distributor',
                          onTap: () => state.go('aTransferNew'),
                        ),
                        QuickActionCard(
                          icon: const AppIcon(AppIcons.plus, size: 18),
                          iconColor: AppColors.green,
                          iconBg: AppColors.green.withValues(alpha: 0.16),
                          title: 'Add distributor',
                          subtitle: 'GST, place, mobile',
                          onTap: () => state.go('aDistNew'),
                        ),
                        QuickActionCard(
                          icon: const AppIcon(AppIcons.search, size: 18),
                          iconColor: AppColors.gold,
                          iconBg: const Color(0x57F1B353),
                          title: 'Trace a serial',
                          subtitle: 'Full chain of custody',
                          onTap: () => state.go('aLookup'),
                        ),
                        QuickActionCard(
                          icon: const AppIcon(AppIcons.chartColumn, size: 18),
                          iconColor: AppColors.orange,
                          iconBg: AppColors.orange.withValues(alpha: 0.16),
                          title: 'Reports',
                          subtitle: 'Export CSV',
                          onTap: () => state.go('aReports'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  EntranceIn(
                    index: 3,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Recent transfers',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        TextButton(
                          onPressed: () => state.go('aTransfers'),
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
                  if (topTransfers.isEmpty)
                    const EntranceIn(
                      index: 4,
                      child: EmptyState(
                        title: 'No transfers yet',
                        body:
                            'Stock you send to distributors will appear here.',
                      ),
                    )
                  else
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (var i = 0; i < topTransfers.length; i++)
                            EntranceIn(
                              index: 4 + i,
                              offset: 8,
                              child: CardListRow(
                                showDivider: i != topTransfers.length - 1,
                                onTap: () =>
                                    state.openTransfer(topTransfers[i]),
                                child: _transferRow(topTransfers[i]),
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

  Widget _transferRow(TransferRecord t) {
    final style = kStatusStyle[t.status.wire]!;
    return Row(
      children: [
        StatusPill(label: t.status.wire, tint: style.tint, color: style.color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.toName ?? t.toOrgId,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${t.rangeLabel} · ${t.dateLabel}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Text(
          '${t.qty}',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.forest,
          ),
        ),
      ],
    );
  }
}
