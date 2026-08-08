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

    return Container(
      color: AppColors.forest,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const AppIcon(
                  AppIcons.check,
                  size: 30,
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Transfer complete',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${transfer.qty} units are now with '
                '${transfer.toName ?? transfer.toOrgId}.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.78),
                  height: 1.55,
                ),
              ),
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
                    const EyebrowLabel('Transfer ID'),
                    const SizedBox(height: 8),
                    Text(
                      transfer.id,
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
                    KeyValueRow(label: 'Range', value: transfer.rangeLabel, mono: true),
                    const SizedBox(height: 14),
                    KeyValueRow(
                      label: 'To',
                      value: [
                        transfer.toName ?? transfer.toOrgId,
                        if ((transfer.toPlace ?? '').isNotEmpty) transfer.toPlace!,
                      ].join(' · '),
                    ),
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
