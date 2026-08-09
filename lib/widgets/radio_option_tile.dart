import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';

/// Dotted-ring radio (or, with [square], checkbox) picker row used for
/// distributor/dealer/replacement selection lists (New transfer, Escalate,
/// filter sheets, etc).
class RadioOptionTile extends StatelessWidget {
  const RadioOptionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.mono = false,
    this.square = false,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool mono;

  /// Renders a checkbox instead of a radio dot — for multi-select lists.
  final bool square;

  @override
  Widget build(BuildContext context) {
    // Picking an option washes the tile gold and grows the dot into the ring,
    // rather than repainting both between frames — with a whole column of
    // these, the movement is what tells you which one you just chose.
    return TapScale(
      child: AnimatedContainer(
        duration: AppDurations.base,
        curve: AppCurves.standard,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.gold.withValues(alpha: 0.08)
              : Colors.white,
          border: Border.all(
            color: selected ? AppColors.gold : AppColors.border,
          ),
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  if (square)
                    AnimatedContainer(
                      duration: AppDurations.base,
                      curve: AppCurves.standard,
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: selected ? AppColors.gold : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: selected
                              ? AppColors.gold
                              : const Color(0xFFCFCFCF),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: AnimatedScale(
                          scale: selected ? 1 : 0,
                          duration: AppDurations.base,
                          curve: Curves.easeOutBack,
                          child: const AppIcon(
                            AppIcons.check,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    )
                  else
                    AnimatedContainer(
                      duration: AppDurations.base,
                      curve: AppCurves.standard,
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? AppColors.gold
                              : const Color(0xFFCFCFCF),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: AnimatedScale(
                          scale: selected ? 1 : 0,
                          duration: AppDurations.base,
                          curve: Curves.easeOutBack,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.gold,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: mono
                              ? monoStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                )
                              : const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
