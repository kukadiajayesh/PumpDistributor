import 'package:flutter/material.dart';
import '../../models/trace.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/timeline.dart';

class AdminLookupScreen extends StatefulWidget {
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
    return Column(
      children: [
        // Not a tab destination, so without this the screen had no exit at all.
        BrandHeader(
          eyebrow: 'Admin',
          title: 'Trace a serial',
          onBack: s.back,
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: PlainField(
                          controller: _lookup,
                          placeholder: '06260014',
                          mono: true,
                          height: 52,
                          fontSize: 18,
                          keyboardType: TextInputType.number,
                          onChanged: s.setLookup,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 64,
                        height: 52,
                        child: Material(
                          color: AppColors.forest,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                            onTap: s.doLookup,
                            child: const AppIcon(
                              AppIcons.search,
                              size: 22,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (s.lookupFound) ...[
                    const SizedBox(height: 20),
                    Container(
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
                    const SizedBox(height: 12),
                    _WarrantyBanner(trace: s.trace!),
                  ],
                  if (s.lookupMissing) ...[
                    const SizedBox(height: 36),
                    const EmptyState(
                      title: 'Serial not found',
                      body:
                          'No pump with this serial exists in the system. Check the digits on the nameplate.',
                    ),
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

/// Green when the cover is still live, amber once it has run out — the serial
/// still traces either way.
class _WarrantyBanner extends StatelessWidget {
  const _WarrantyBanner({required this.trace});
  final SerialTrace trace;

  @override
  Widget build(BuildContext context) {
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

    final active = trace.warrantyActive;
    final accent = active ? AppColors.greenDark : AppColors.orangeDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: (active ? AppColors.green : AppColors.orange)
            .withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EyebrowLabel(
            active ? 'Warranty active' : 'Warranty expired',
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
        ],
      ),
    );
  }
}
