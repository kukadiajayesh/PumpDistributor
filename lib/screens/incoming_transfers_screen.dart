import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/headers.dart';
import '../models/organization.dart';
import '../models/transfer.dart';

/// Read-only history of transfers received — shared by the distributor
/// (`dIncoming`) and dealer (`lIncoming`) roles, same layout as
/// `AdminTransfersScreen`'s own list but for `incomingTransfers` rather than
/// `transfers`, and no accept/reject step (that state machine is gone — see
/// `AppState.openIncomingTransfer`).
class IncomingTransfersScreen extends StatelessWidget with PinnedHeaderScreen {
  const IncomingTransfersScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final isDistributor = state.orgRole == OrgRole.distributor;
    final list = state.incomingTransfers;
    return ScreenFrame(
      header: BrandHeader(
        eyebrow: isDistributor ? 'Distributor' : 'Dealer',
        title: 'Incoming stock',
        // Not a tab destination — reached from the dashboard's quick
        // action, so without this the screen had no exit at all.
        onBack: state.back,
      ),
      body: Column(
        children: [
          Expanded(
            child: list.isEmpty
                ? const EmptyState(
                    icon: AppIcons.inbox,
                    title: 'Nothing here yet',
                    body: 'Stock sent to you will show up here.',
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                    children: [
                      for (final (i, t) in list.indexed) ...[
                        EntranceIn(
                          key: ValueKey(t.id),
                          index: i,
                          child: _IncomingCard(
                            transfer: t,
                            onTap: () => state.openIncomingTransfer(t),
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

class _IncomingCard extends StatelessWidget {
  const _IncomingCard({required this.transfer, required this.onTap});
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
                      if ((transfer.invoicePath ?? '').isNotEmpty)
                        const AppIcon(
                          AppIcons.receipt,
                          size: 14,
                          color: AppColors.textFaint,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'From ${transfer.fromName ?? transfer.fromOrgId}',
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
