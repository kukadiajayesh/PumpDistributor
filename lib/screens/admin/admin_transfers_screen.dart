import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../models/transfer.dart';

class AdminTransfersScreen extends StatelessWidget {
  const AdminTransfersScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final list = state.transfers;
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
        Expanded(
          child: list.isEmpty
              ? const EmptyState(
                  icon: AppIcons.package,
                  title: 'Nothing here yet',
                  body: 'Transfers you send will show up here.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  children: [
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

class _TransferCard extends StatelessWidget {
  const _TransferCard({required this.transfer, required this.onTap});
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
