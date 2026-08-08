import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/timeline.dart';
import '../../util/dates.dart';

class AdminTransferDetailScreen extends StatelessWidget {
  const AdminTransferDetailScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final transfer = state.selectedTransfer;
    if (transfer == null) {
      return const EmptyState(
        icon: AppIcons.package,
        title: 'No transfer selected',
        body: 'Pick one from the transfers list to see its details.',
      );
    }

    final serials = transfer.sampleSerials();
    final remaining = transfer.qty - serials.length;
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: AppColors.forest,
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
                '${transfer.qty} units',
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
              const SizedBox(height: 8),
              Text(
                [
                  'To ${transfer.toName ?? transfer.toOrgId}',
                  if ((transfer.toPlace ?? '').isNotEmpty) transfer.toPlace!,
                ].join(' · '),
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Status',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppCard(
                    child: TimelineList(
                      steps: [
                        TimelineStepData(
                          title: 'Created by ${transfer.fromName ?? "sender"}',
                          when: formatLongDate(transfer.createdAt),
                          // `done` marks the milestone the transfer has
                          // actually reached, so only the latest one is set.
                          done: transfer.shippedAt == null,
                        ),
                        TimelineStepData(
                          title: 'Marked shipped',
                          when: transfer.shippedAt == null
                              ? 'Not shipped yet'
                              : formatLongDate(transfer.shippedAt!),
                          done: transfer.shippedAt != null &&
                              transfer.deliveredAt == null,
                        ),
                        TimelineStepData(
                          title: 'Delivery confirmed by receiver',
                          when: transfer.deliveredAt == null
                              ? 'Awaiting confirmation'
                              : formatLongDate(transfer.deliveredAt!),
                          done: transfer.deliveredAt != null,
                        ),
                      ],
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
                  AppCard(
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
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
