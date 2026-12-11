import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../models/return_record.dart';

class AdminReturnsScreen extends StatelessWidget with PinnedHeaderScreen {
  const AdminReturnsScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ScreenFrame(
      header: const BrandHeader(eyebrow: 'Admin', title: 'Damaged returns'),
      body: Column(
        children: [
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
                          key: ValueKey(r.id),
                          index: i,
                          child: _ReturnCard(
                            item: r,
                            seen: state.returnSeen(r.id),
                            onTap: () => state.openReturn(r),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReturnCard extends StatelessWidget {
  const _ReturnCard({
    required this.item,
    required this.seen,
    required this.onTap,
  });
  final ReturnRecord item;

  /// Whether Admin has opened this entry's detail screen this session —
  /// not a decision, just "has anyone looked at this yet".
  final bool seen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
                      if (!seen)
                        const StatusPill(
                          label: 'unread',
                          tint: Color(0x24ED3835),
                          color: Color(0xFFC22E2B),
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
