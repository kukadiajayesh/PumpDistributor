import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Confirms an admin-initiated transfer landed straight with the receiver.
///
/// Reached only from [AppState.createTransfer] — admin ships and the
/// receiver's confirmation happen in the same step (see `create_transfer()`
/// in `supabase/schema.sql`), so there is no created/shipped stopover to show
/// a status timeline for. This mirrors `OrgCreatedScreen`'s shape: a plain
/// confirmation card is what's left once there's nothing left to track.
class AdminTransferDoneScreen extends StatelessWidget {
  const AdminTransferDoneScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final transfer = state.selectedTransfer;
    if (transfer == null) {
      return const EmptyState(
        icon: AppIcons.package,
        title: 'No transfer to show',
        body: 'Start a new transfer from the transfers list.',
      );
    }

    // Every range sent in the same submission, oldest serial first.
    final batch = state.lastBatch.any((t) => t.id == transfer.id)
        ? state.lastBatch
        : [transfer];
    final units = batch.fold<int>(0, (sum, t) => sum + t.qty);

    return Container(
      color: AppColors.forest,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const AppIcon(
                  AppIcons.check,
                  size: 46,
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Transfer complete',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$units ${units == 1 ? 'unit is' : 'units are'} now with '
                '${transfer.toName ?? transfer.toOrgId}.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.78),
                  height: 1.55,
                ),
              ),
              if ((transfer.fromName ?? '').isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Sent by ${transfer.fromName}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.6),
                    height: 1.5,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EyebrowLabel(batch.length > 1 ? 'Transfer IDs' : 'Transfer ID'),
                    const SizedBox(height: 8),
                    Text(
                      batch.length > 1
                          ? '${batch.first.id} – ${batch.last.id}'
                          : transfer.id,
                      style: monoStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppColors.forest,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1),
                    ),
                    for (final (i, t) in batch.indexed) ...[
                      if (i > 0) const SizedBox(height: 10),
                      KeyValueRow(
                        label: t.isReplacement
                            ? 'Replacement · ${t.qty}'
                            : batch.length > 1
                            ? 'Range ${i + 1} · ${t.qty}'
                            : 'Range · ${t.qty}',
                        value: t.rangeLabel,
                        mono: true,
                      ),
                      if (t.modelLabel != null) ...[
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            t.modelLabel!,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1),
                    ),
                    const EyebrowLabel('Distributor'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.forest.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: const AppIcon(
                            AppIcons.users,
                            size: 18,
                            color: AppColors.forest,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                transfer.toName ?? transfer.toOrgId,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                transfer.toPlace ?? '',
                                style: monoStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if ((transfer.toMobile ?? '').isNotEmpty) ...[
                      const SizedBox(height: 14),
                      KeyValueRow(label: 'Mobile', value: transfer.toMobile!, mono: true),
                    ],
                    if ((transfer.toGst ?? '').isNotEmpty) ...[
                      const SizedBox(height: 14),
                      KeyValueRow(label: 'GST', value: transfer.toGst!, mono: true),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              PrimaryPillButton(
                label: 'Back to transfers',
                background: AppColors.goldFill,
                foreground: AppColors.forest,
                onPressed: () => state.go('aTransfers', asRoot: true),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: () => state.go('aDash'),
                  child: Text(
                    'Back to home',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
