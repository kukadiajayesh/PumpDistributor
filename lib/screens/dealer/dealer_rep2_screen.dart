import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/headers.dart';
import '../../widgets/radio_option_tile.dart';

class DealerRep2Screen extends StatelessWidget {
  const DealerRep2Screen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          BackTitleBar(
            title: 'Pick replacement',
            subtitle: 'STEP 2 · FROM YOUR OWN STOCK',
            onBack: () => s.go('lRep1'),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pageBackground,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Row(
                      children: [
                        Text(
                          s.rSerialShown,
                          style: monoStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.red,
                          ).copyWith(decoration: TextDecoration.lineThrough),
                        ),
                        const Expanded(
                          child: Center(
                            child: AppIcon(
                              AppIcons.arrowRight,
                              size: 18,
                              color: AppColors.iconMuted,
                            ),
                          ),
                        ),
                        Text(
                          s.rNewShown,
                          style: monoStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  EyebrowLabel('Available in your stock · ${s.stockCount}'),
                  const SizedBox(height: 9),
                  if (s.replacementOptions.isEmpty)
                    const Text(
                      'You have no units in stock to swap in.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  for (final o in s.replacementOptions) ...[
                    RadioOptionTile(
                      title: o.serial,
                      subtitle: o.note,
                      selected: s.rNew == o.serial,
                      onTap: () => s.pickReplacement(o.serial),
                      mono: true,
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.green.withValues(alpha: 0.10),
                      border: Border.all(
                        color: AppColors.green.withValues(alpha: 0.3),
                      ),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowLabel(
                          'Warranty carried over',
                          color: AppColors.greenDark,
                        ),
                        const SizedBox(height: 6),
                        Text.rich(
                          TextSpan(
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.greenDark,
                              height: 1.5,
                            ),
                            children: [
                              const TextSpan(
                                text:
                                    'The new unit keeps the original end date — ',
                              ),
                              TextSpan(
                                text: s.rWarrantyEndShown,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const TextSpan(
                                text: '. No new warranty period starts.',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (s.rErr.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      s.rErr,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.red,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  PrimaryPillButton(
                    label: s.replacing ? 'Swapping…' : 'Confirm swap',
                    loading: s.replacing,
                    onPressed: s.replacing ? null : s.doReplace,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
