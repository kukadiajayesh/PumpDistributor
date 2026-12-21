import 'package:flutter/material.dart';
import '../../models/organization.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/radio_option_tile.dart';
import '../../widgets/upload_toggle.dart';
import '../../theme/app_motion.dart';

/// Returns faulty (swapped-out) units one level up the chain: a dealer to its
/// distributor, a distributor to Admin. Several units can go at once; there
/// is no approval step and no fault description.
class DealerReturnNewScreen extends StatelessWidget with PinnedHeaderScreen {
  const DealerReturnNewScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final isDistributor = s.orgRole == OrgRole.distributor;
    final target = isDistributor ? 'Admin' : 'distributor';
    final held = s.damagedHeld;
    final picked = s.retSelected.where((x) => held.any((u) => u.serial == x));
    return ScreenFrame(
      background: Colors.white,
      header: BackTitleBar(
        title: 'Return faulty units',
        subtitle: 'TO ${target.toUpperCase()}',
        onBack: s.back,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoCard(
                    body: isDistributor
                        ? 'Faulty units your dealers returned go back to Admin. '
                              'Admin sends the same number of replacements, of '
                              'the same product type, with your next stock.'
                        : 'Faulty units you swapped out for farmers go back to '
                              'your distributor. They send the same number of '
                              'replacements, of the same product type, with '
                              'your next stock.',
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: EyebrowLabel(
                          isDistributor
                              ? 'Faulty units held by you'
                              : 'Swapped-out units held by you',
                        ),
                      ),
                      if (held.length > 1)
                        TextButton(
                          onPressed: s.selectAllReturns,
                          child: Text(
                            picked.length == held.length
                                ? 'Clear all'
                                : 'Select all',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.forest,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  if (held.isEmpty)
                    Text(
                      isDistributor
                          ? 'No faulty units with you. They appear here when '
                                'your dealers return them.'
                          : 'You are not holding any swapped-out units. '
                                'Replace a faulty pump first, then return it '
                                'from here.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  for (final d in held) ...[
                    RadioOptionTile(
                      title: d.serial,
                      subtitle: d.note,
                      selected: s.retSelected.contains(d.serial),
                      onTap: () => s.toggleReturnSerial(d.serial),
                      mono: true,
                      square: true,
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 16),
                  // Dealers can attach a photo; distributors returning to Admin
                  // do not.
                  if (!isDistributor) ...[
                    const EyebrowLabel('Photo · optional'),
                    const SizedBox(height: 9),
                    InvoiceAttachSection(
                      photoName: 'Photo of faulty units',
                      invoiceBytes: s.retPhotoBytes,
                      invoiceMeta: s.retPhotoMeta,
                      attaching: s.retAttaching,
                      error: '',
                      onTakePhoto: s.attachReturnPhoto,
                      onChoosePhoto: s.attachReturnFromGallery,
                      onClear: s.clearReturnPhoto,
                    ),
                  ],
                ],
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (s.retErr.isNotEmpty) ...[
                  ErrorBanner(message: s.retErr),
                  const SizedBox(height: 12),
                ],
                PrimaryPillButton(
                  label: s.returning
                      ? 'Sending…'
                      : picked.isEmpty
                      ? 'Return to $target'
                      : 'Return ${picked.length} to $target',
                  loading: s.returning,
                  onPressed: s.returning ? null : s.submitFaultyReturn,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
