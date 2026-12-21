import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../models/transfer.dart';

class AdminTransfersScreen extends StatelessWidget with PinnedHeaderScreen {
  const AdminTransfersScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final all = state.transfers;
    final list = state.transfersFiltered;
    return ScreenFrame(
      header: BrandHeader(
        eyebrow: 'Admin',
        title: 'Stock transfers',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleIconButton(
              icon: const AppIcon(AppIcons.sliders, size: 17),
              onTap: state.openTransferFilter,
              background: Colors.white.withValues(alpha: 0.08),
              foreground: Colors.white,
              border: Colors.white.withValues(alpha: 0.25),
              badge: state.transferFiltersActive,
            ),
            const SizedBox(width: 10),
            HeaderPillButton(
              label: '+ New',
              onTap: () => state.go('aTransferNew'),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: all.isEmpty
                ? const EmptyState(
                    icon: AppIcons.package,
                    title: 'Nothing here yet',
                    body: 'Transfers you send will show up here.',
                  )
                : list.isEmpty
                ? const EmptyState(
                    icon: AppIcons.sliders,
                    title: 'No matches',
                    body: 'No transfers match these filters.',
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                    children: [
                      for (final (i, t) in list.indexed) ...[
                        EntranceIn(
                          key: ValueKey(t.id),
                          index: i,
                          child: TransferCard(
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
      ),
    );
  }
}

class TransferCard extends StatelessWidget {
  const TransferCard({super.key, required this.transfer, required this.onTap});
  final TransferRecord transfer;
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
                  Text(
                    transfer.id,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppColors.forest,
                    ),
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
                      Expanded(
                        child: Text(
                          [
                            '${transfer.qty} units',
                            if (transfer.modelLabel != null)
                              transfer.modelLabel!,
                            if (transfer.isReplacement) 'Replacement',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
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
