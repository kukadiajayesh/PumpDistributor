import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dashboard_bits.dart';
import '../../widgets/headers.dart';
import '../../data/mock_data.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final topTransfers = kTransfers.take(3).toList();
    return Column(
      children: [
        NavyHeader(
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
                    const Text(
                      '7',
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
                          'from 4 dealers · oldest 6 days',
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
                  background: Colors.white,
                  foreground: AppColors.navy,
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
                  Row(
                    children: [
                      const StatCard(
                        label: 'Sales this month',
                        value: '1,248',
                        delta: '▲ 12% vs June',
                      ),
                      const SizedBox(width: 12),
                      const StatCard(
                        label: 'Stock in network',
                        value: '3,410',
                        delta: 'across 18 distributors',
                        deltaColor: AppColors.textSecondary,
                      ),
                    ],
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
                        iconColor: AppColors.cerulean,
                        iconBg: const Color(0x3D64C3EA),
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
                  const SizedBox(height: 22),
                  Row(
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
                        for (var i = 0; i < topTransfers.length; i++)
                          CardListRow(
                            showDivider: i != topTransfers.length - 1,
                            onTap: () => state.go('aTransferDetail'),
                            child: _transferRow(topTransfers[i]),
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

  Widget _transferRow(Transfer t) {
    final style = kStatusStyle[t.status]!;
    return Row(
      children: [
        StatusPill(label: t.status, tint: style.tint, color: style.color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.to,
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
                '${t.range} · ${t.date}',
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
            color: AppColors.navy,
          ),
        ),
      ],
    );
  }
}
