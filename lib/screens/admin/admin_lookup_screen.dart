import 'package:flutter/material.dart';
import '../../models/trace.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/replacement_link.dart';
import '../../widgets/timeline.dart';

class AdminLookupScreen extends StatefulWidget with PinnedHeaderScreen {
  const AdminLookupScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AdminLookupScreen> createState() => _AdminLookupScreenState();
}

class _AdminLookupScreenState extends State<AdminLookupScreen> {
  late final TextEditingController _lookup;

  @override
  void initState() {
    super.initState();
    _lookup = TextEditingController(text: widget.state.lookup);
  }

  @override
  void dispose() {
    _lookup.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ScreenFrame(
      // Not a tab destination, so without this the screen had no exit at all.
      header: BrandHeader(
        eyebrow: 'Admin',
        title: 'Warranty check',
        onBack: s.back,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SerialLookupField(
                      controller: _lookup,
                      onChanged: s.setLookup,
                      onSearch: s.doLookup,
                      // This screen sits on the grey page background, where the
                      // default off-white fill leaves the field barely visible.
                      fillColor: Colors.white,
                    ),
                    // The answer to a search is the one thing on this screen the
                    // user is waiting for, so it arrives rather than appears.
                    // Keyed on the serial, so a second search plays again.
                    if (s.lookupFound) ...[
                      const SizedBox(height: 20),
                      EntranceIn(
                        key: ValueKey('found-${s.trace!.serial}'),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.pageBackground,
                            borderRadius: BorderRadius.circular(AppRadii.md),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const EyebrowLabel('Chain of custody'),
                              const SizedBox(height: 14),
                              ChainTimeline(
                                steps: [
                                  for (final c in s.trace!.steps)
                                    ChainStepData(
                                      stage: c.stage,
                                      who: c.who,
                                      when: c.whenLabel,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      EntranceIn(
                        key: ValueKey('warranty-${s.trace!.serial}'),
                        index: 1,
                        child: _WarrantyBanner(trace: s.trace!),
                      ),
                      const SizedBox(height: 12),
                      ReplacementLinkNote(
                        trace: s.trace!,
                        onCheckSerial: (serial) {
                          _lookup.text = serial;
                          s.setLookup(serial);
                          s.doLookup();
                        },
                      ),
                    ],
                    if (s.lookupMissing) ...[
                      const SizedBox(height: 36),
                      EntranceIn(
                        key: ValueKey('missing-${s.trace!.serial}'),
                        child: const EmptyState(
                          icon: AppIcons.search,
                          title: 'Serial not found',
                          body:
                              'No pump with this serial exists in the system. Check the digits on the nameplate.',
                        ),
                      ),
                    ],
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

/// Green when the cover is still live, amber once it has run out — the serial
/// still traces either way.
class _WarrantyBanner extends StatelessWidget {
  const _WarrantyBanner({required this.trace});
  final SerialTrace trace;

  @override
  Widget build(BuildContext context) {
    // A swapped unit's story is told by the replacement note below it.
    if (!trace.isSold && (trace.isReplaced || trace.isReplacement)) {
      return const SizedBox.shrink();
    }
    if (!trace.isSold) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.pageBackground,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: const Text(
          'Not sold yet — still in the distribution chain.',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    // A swapped-out unit's cover now belongs to the unit that replaced it.
    final active = trace.warrantyActive && !trace.isReplaced;
    final accent = active ? AppColors.greenDark : AppColors.orangeDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: (active ? AppColors.green : AppColors.orange).withValues(
          alpha: 0.14,
        ),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EyebrowLabel(
            active
                ? 'Warranty active'
                : trace.isReplaced
                ? 'Warranty moved to the new unit'
                : 'Warranty expired',
            color: accent,
          ),
          const SizedBox(height: 5),
          Text(
            trace.coverLabel,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              'Farmer ${trace.sale!.farmerName} · ${trace.sale!.farmerMobile}',
              'Sold by ${trace.sale!.dealerName ?? trace.sale!.dealerOrgId}',
              if (trace.sale!.placeLabel != null) trace.sale!.placeLabel!,
            ].join('\n'),
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textPrimary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
