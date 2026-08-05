import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../data/mock_data.dart';

class DistributorIncomingScreen extends StatelessWidget {
  const DistributorIncomingScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const NavyHeader(eyebrow: 'Distributor', title: 'Incoming from Admin'),
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final t in kIncoming) ...[
                    _IncomingCard(
                      transfer: t,
                      done: state.confirmed[t.id] == true,
                      onConfirm: () => state.confirmDelivery(t.id),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (state.toast.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    ToastBanner(message: state.toast),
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
    required this.done,
    required this.onConfirm,
  });
  final IncomingTransfer transfer;
  final bool done;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final waiting = transfer.status == 'created';
    final status = done ? 'delivered' : transfer.status;
    final style = kStatusStyle[status]!;
    final ctaLabel = done
        ? 'Delivered · ${transfer.qty} units added to your stock'
        : waiting
        ? 'Not shipped yet — you can confirm once Admin marks it shipped.'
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
                  color: AppColors.navy,
                ),
              ),
              StatusPill(label: status, tint: style.tint, color: style.color),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            transfer.range,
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
              Text(
                'Shipped ${transfer.date}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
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
                : PrimaryPillButton(label: ctaLabel, onPressed: onConfirm),
          ),
        ],
      ),
    );
  }
}
