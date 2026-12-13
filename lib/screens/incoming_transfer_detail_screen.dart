import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/upload_toggle.dart';
import '../util/dates.dart';
import '../theme/app_motion.dart';

/// Detail view for a row on `IncomingTransfersScreen` — shared by the
/// distributor and dealer roles. Same layout as
/// `admin_transfer_detail_screen.dart` (the sender's own view of the same
/// kind of record) plus the invoice card, read-only throughout.
class IncomingTransferDetailScreen extends StatelessWidget
    with PinnedHeaderScreen {
  const IncomingTransferDetailScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final transfer = state.selectedTransfer;
    if (transfer == null) {
      return const ScreenFrame(
        body: EmptyState(
          icon: AppIcons.inbox,
          title: 'No transfer selected',
          body: 'Pick one from the incoming stock list to see its details.',
        ),
      );
    }

    final serials = transfer.sampleSerials();
    final remaining = transfer.qty - serials.length;
    return ScreenFrame(
      header: Container(
        width: double.infinity,
        color: AppColors.header,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleIconButton(
                  icon: const AppIcon(AppIcons.arrowLeft, size: 20),
                  onTap: state.back,
                  background: Colors.white.withValues(alpha: 0.08),
                  foreground: Colors.white,
                  border: Colors.white.withValues(alpha: 0.25),
                ),
                const SizedBox(width: 14),
                Text(
                  transfer.id,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              [
                '${transfer.qty} units',
                if (transfer.isReplacement) 'replacement',
              ].join(' · '),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              transfer.rangeLabel,
              style: monoStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
            if (transfer.modelLabel != null) ...[
              const SizedBox(height: 4),
              Text(
                transfer.modelLabel!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'From ${transfer.fromName ?? transfer.fromOrgId}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
          ],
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
                    Text(
                      'Received ${formatLongDate(transfer.createdAt)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Serials in transfer',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final s in serials)
                                  SerialChip(
                                    text: s,
                                    borderColor: Colors.transparent,
                                  ),
                              ],
                            ),
                            if (remaining > 0) ...[
                              const SizedBox(height: 12),
                              Text(
                                '+ $remaining more serial${remaining == 1 ? '' : 's'}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.gold,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    InvoiceImageCard(
                      invoicePath: transfer.invoicePath,
                      loadImage: state.loadInvoiceImage,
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
