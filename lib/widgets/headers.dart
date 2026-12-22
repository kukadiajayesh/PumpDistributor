import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// White header bar with a circular back button and a title — used on
/// form / step screens (New distributor, Sell step 1, etc).
class BackTitleBar extends StatelessWidget {
  const BackTitleBar({
    super.key,
    required this.title,
    required this.onBack,
    this.subtitle,
  });

  final String title;
  final VoidCallback onBack;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: Row(
        children: [
          CircleIconButton(
            icon: const AppIcon(AppIcons.arrowLeft, size: 20),
            label: 'Back',
            onTap: onBack,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.forest,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Brand-green header block for list/dashboard screens with eyebrow + title and
/// an optional trailing action (notif bell, "+ Add" pill, back button).
class BrandHeader extends StatelessWidget {
  const BrandHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.trailing,
    this.onBack,
    this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 16),
  });

  final String eyebrow;
  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;
  final Widget? child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      color: AppColors.header,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (onBack != null) ...[
                CircleIconButton(
                  icon: const AppIcon(AppIcons.arrowLeft, size: 20),
                  label: 'Back',
                  onTap: onBack!,
                  background: Colors.white.withValues(alpha: 0.08),
                  foreground: Colors.white,
                  border: Colors.white.withValues(alpha: 0.25),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow.toUpperCase(),
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.3,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (child != null) ...[const SizedBox(height: 18), child!],
        ],
      ),
    );
  }
}

/// "+ Add" small pill button, top-right of list headers.
class HeaderPillButton extends StatelessWidget {
  const HeaderPillButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TapScale(
      scale: 0.93,
      child: Material(
        color: AppColors.goldFill,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Text(
              label,
              style: actionLabelStyle(color: AppColors.forest, size: 10),
            ),
          ),
        ),
      ),
    );
  }
}
