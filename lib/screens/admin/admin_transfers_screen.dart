import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../theme/status_styles.dart';
import '../../models/transfer.dart';

class AdminTransfersScreen extends StatelessWidget {
  const AdminTransfersScreen({super.key, required this.state});
  final AppState state;

  static const _filters = ['all', 'created', 'shipped', 'delivered'];

  @override
  Widget build(BuildContext context) {
    final list = state.transfersFiltered;
    return Column(
      children: [
        BrandHeader(
          eyebrow: 'Admin',
          title: 'Stock transfers',
          trailing: HeaderPillButton(
            label: '+ New',
            onTap: () => state.go('aTransferNew'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final f in _filters) ...[
                  _FilterChip(
                    label: f == 'all'
                        ? 'All'
                        : f[0].toUpperCase() + f.substring(1),
                    active: state.tFilter == f,
                    onTap: () => state.setTFilter(f),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(
                  icon: AppIcons.package,
                  title: 'Nothing here yet',
                  body: 'No transfers match this status. Try another filter.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  children: [
                    // Keyed on the row, so changing the filter animates in the
                    // cards that were not showing before and leaves the ones
                    // that were where they are.
                    for (final (i, t) in list.indexed) ...[
                      EntranceIn(
                        key: ValueKey(t.id),
                        index: i,
                        child: _TransferCard(
                          transfer: t,
                          onTap: () => state.openTransfer(t),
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Selection fills the chip rather than repainting it, so the eye can
    // follow which one took the tap.
    return TapScale(
      scale: 0.94,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: active ? 1.0 : 0.0),
        duration: AppDurations.base,
        curve: AppCurves.standard,
        builder: (context, t, _) {
          final fill = Color.lerp(Colors.white, AppColors.forest, t)!;
          final border = Color.lerp(AppColors.border, AppColors.forest, t)!;
          final text = Color.lerp(AppColors.textSecondary, Colors.white, t)!;
          return Material(
            color: fill,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              onTap: onTap,
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: border),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: text,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TransferCard extends StatelessWidget {
  const _TransferCard({required this.transfer, required this.onTap});
  final TransferRecord transfer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = kStatusStyle[transfer.status.wire]!;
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
                        transfer.id,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: AppColors.forest,
                        ),
                      ),
                      StatusPill(
                        label: transfer.status.wire,
                        tint: style.tint,
                        color: style.color,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    transfer.toName ?? transfer.toOrgId,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    transfer.rangeLabel,
                    style: monoStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${transfer.qty} units',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        transfer.dateLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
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
