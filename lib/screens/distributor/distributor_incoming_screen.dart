import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../theme/status_styles.dart';
import '../../models/transfer.dart';

class DistributorIncomingScreen extends StatelessWidget {
  const DistributorIncomingScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const BrandHeader(eyebrow: 'Distributor', title: 'Incoming from Admin'),
        Expanded(
          child: state.incoming.isEmpty
              ? const EmptyState(
                  icon: AppIcons.inbox,
                  title: 'Nothing incoming',
                  body:
                      'Stock sent to you by Admin will appear here to confirm.',
                )
              : SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (i, t) in state.incoming.indexed) ...[
                          EntranceIn(
                            index: i,
                            child: _IncomingCard(
                              transfer: t,
                              busy: state.confirming.contains(t.id),
                              onConfirm: () => state.confirmDelivery(t.id),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _IncomingCard extends StatelessWidget {
  const _IncomingCard({
    required this.transfer,
    required this.busy,
    required this.onConfirm,
  });
  final TransferRecord transfer;

  /// True while this card's confirmation is in flight.
  final bool busy;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final done = transfer.isDelivered;
    final waiting = transfer.isAwaitingShipment;
    final style = kStatusStyle[transfer.status.wire]!;
    final ctaLabel = done
        ? 'Delivered · ${transfer.qty} units added to your stock'
        : waiting
        ? 'Not shipped yet — you can confirm once Admin marks it shipped.'
        : busy
        ? 'Confirming…'
        : 'Confirm delivery';
    return AppCard(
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
          const SizedBox(height: 9),
          Text(
            transfer.rangeLabel,
            style: monoStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 7),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${transfer.qty} units',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              // Flexible so a longer status ("Not shipped yet") shortens
              // instead of overflowing the card.
              Flexible(
                child: Text(
                  transfer.shippedSummary,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: done || waiting
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 14,
                    ),
                    decoration: BoxDecoration(
                      color: done
                          ? AppColors.green.withValues(alpha: 0.14)
                          : AppColors.orange.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: Text(
                      ctaLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                        color: done
                            ? AppColors.greenDark
                            : AppColors.orangeDark2,
                      ),
                    ),
                  )
                : PrimaryPillButton(
                    label: ctaLabel,
                    loading: busy,
                    onPressed: busy ? null : onConfirm,
                  ),
          ),
        ],
      ),
    );
  }
}
