import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../theme/status_styles.dart';
import '../../models/return_record.dart';

class AdminReturnsScreen extends StatelessWidget {
  const AdminReturnsScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final pending = state.metrics.pendingReturns;
    return Column(
      children: [
        const BrandHeader(eyebrow: 'Admin', title: 'Damaged returns'),
        if (pending > 0)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            color: AppColors.orange.withValues(alpha: 0.10),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    color: AppColors.orange,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$pending',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '$pending unit${pending == 1 ? '' : 's'} escalated from '
                    'dealers are waiting on you.',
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
        Expanded(
          child: state.returns.isEmpty
              ? const EmptyState(
                  icon: AppIcons.rotateCcw,
                  title: 'Nothing escalated',
                  body: 'Damaged units sent up by dealers will appear here.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  children: [
                    for (final (i, r) in state.returns.indexed) ...[
                      EntranceIn(
                        index: i,
                        child: _ReturnCard(
                          item: r,
                          onTap: () => state.openReturn(r),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _ReturnCard extends StatelessWidget {
  const _ReturnCard({required this.item, required this.onTap});
  final ReturnRecord item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = kStatusStyle[item.status.wire] ?? kStatusStyle['pending']!;
    return TapScale(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadii.md),
          boxShadow: AppShadows.card,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.md),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.serial,
                        style: monoStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.forest,
                        ),
                      ),
                      StatusPill(
                        label: item.status.wire,
                        tint: style.tint,
                        color: style.color,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.reason,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${item.dealerName ?? item.dealerOrgId} · ${item.ageLabel}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
