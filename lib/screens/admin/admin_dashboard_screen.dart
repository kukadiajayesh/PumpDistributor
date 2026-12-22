import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../models/metrics.dart';
import '../../models/transfer.dart';
import '../../util/format.dart';

class AdminDashboardScreen extends StatelessWidget with PinnedHeaderScreen {
  const AdminDashboardScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final metrics = state.metrics;
    final topTransfers = state.transfers.take(3).toList();
    return ScreenFrame(
      header: BrandHeader(
        eyebrow: 'Admin',
        title: 'Network overview',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleIconButton(
              icon: const AppIcon(AppIcons.bell, size: 19),
              label: state.hasUnreadNotifications
                  ? 'Notifications, new'
                  : 'Notifications',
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
              imagePath: state.myOrg?.avatarPath,
              onTap: () => state.go('sysProfile'),
            ),
          ],
        ),
        child: state.faultyOwed.any((o) => o.owed > 0)
            ? ReplacementsToSendCard(state: state)
            : null,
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
                    // The dashboard reveals itself top to bottom on arrival:
                    // figures first, then what to do about them, then the log.
                    EntranceIn(
                      child: _overviewCard(metrics, () => state.go('aDist')),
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
                            onTap: state.startNewTransfer,
                          ),
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.plus, size: 18),
                            iconColor: AppColors.green,
                            iconBg: AppColors.green.withValues(alpha: 0.16),
                            title: 'Add distributor',
                            subtitle: 'Place, mobile, GST optional',
                            onTap: () => state.go('aDistNew'),
                          ),
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.search, size: 18),
                            iconColor: AppColors.gold,
                            iconBg: const Color(0x57F1B353),
                            title: 'Warranty check',
                            subtitle: 'Cover and chain of custody',
                            onTap: () => state.go('aLookup'),
                          ),
                          QuickActionCard(
                            icon: const AppIcon(AppIcons.package, size: 18),
                            iconColor: AppColors.forest,
                            iconBg: AppColors.forest.withValues(alpha: 0.08),
                            title: 'Product types',
                            subtitle: 'Add, edit or remove types',
                            onTap: () => state.go('aTypes'),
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
                    if (topTransfers.isEmpty)
                      const EntranceIn(
                        index: 4,
                        child: EmptyState(
                          icon: AppIcons.package,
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
      ),
    );
  }

  /// Sales/stock figures and the network directory used to be two separate
  /// cards. One glance at either only half-answers "how's the network doing",
  /// so they're one card now — the network row stays its own tap target
  /// (goes to the directory) rather than the whole card, since the top
  /// figures aren't navigable anywhere.
  Widget _overviewCard(DashboardMetrics metrics, VoidCallback onNetworkTap) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _figureColumn(
                label: 'Sales this month',
                value: thousands(metrics.salesThisMonth),
                delta: metrics.salesDeltaLabel,
              ),
              Container(
                width: 1,
                height: 46,
                color: AppColors.divider,
                margin: const EdgeInsets.symmetric(horizontal: 14),
              ),
              _figureColumn(
                label: 'Stock in network',
                value: thousands(metrics.networkStock),
                delta: 'across ${metrics.distributorCount} distributors',
                deltaColor: AppColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 12),
          TapScale(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onNetworkTap,
                child: Column(
                  key: const ValueKey('adminNetworkSection'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(child: EyebrowLabel('Network')),
                        const AppIcon(
                          AppIcons.chevronRight,
                          color: AppColors.iconMuted,
                          size: 16,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cellColumn(
                          'Distributors',
                          thousands(metrics.distributorCount),
                        ),
                        Container(
                          width: 1,
                          height: 34,
                          color: AppColors.divider,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        _cellColumn('Dealers', thousands(metrics.dealerCount)),
                      ],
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

  Widget _figureColumn({
    required String label,
    required String value,
    String? delta,
    Color deltaColor = AppColors.green,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EyebrowLabel(label),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppColors.forest,
            ),
          ),
          if (delta != null) ...[
            const SizedBox(height: 2),
            Text(
              delta,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: deltaColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _cellColumn(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.forest,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label.toUpperCase(),
            style: eyebrowStyle(color: AppColors.textFaint),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _transferRow(TransferRecord t) {
    return Row(
      children: [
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

/// Replacements Admin still owes the distributors that returned faulty units.
/// Sits in the dashboard header, and only while something is owed.
class ReplacementsToSendCard extends StatelessWidget {
  const ReplacementsToSendCard({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final rows = state.faultyOwed.where((o) => o.owed > 0).toList();
    final total = rows.fold<int>(0, (sum, o) => sum + o.owed);
    final who = rows.map((o) => o.orgId).toSet().length;
    const shown = 3;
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
            'REPLACEMENTS TO SEND',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.3,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$total ${total == 1 ? 'unit' : 'units'} owed to '
            '$who ${who == 1 ? 'distributor' : 'distributors'}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          for (final o in rows.take(shown))
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${o.orgName} · ${o.modelLabel ?? 'Untyped'} × ${o.owed}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ),
          if (rows.length > shown)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '+ ${rows.length - shown} more',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ),
          const SizedBox(height: 12),
          PrimaryPillButton(
            label: 'Send replacements',
            background: AppColors.goldFill,
            foreground: AppColors.forest,
            height: 42,
            fontSize: 10,
            onPressed: state.sendOwedReplacements,
          ),
        ],
      ),
    );
  }
}
