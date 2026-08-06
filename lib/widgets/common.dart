import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Small uppercase, wide-tracked label used as a section eyebrow.
class EyebrowLabel extends StatelessWidget {
  const EyebrowLabel(
    this.text, {
    super.key,
    this.color = AppColors.textSecondary,
  });
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(text.toUpperCase(), style: eyebrowStyle(color: color));
  }
}

/// White rounded card with the soft shadow used everywhere in the design.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.color = Colors.white,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadii.md),
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
  }
}

/// Circular icon button used for back arrows / notification bells.
///
/// [icon] is a widget rather than an [IconData] because the design sizes each
/// glyph independently of its circle (a 20px arrow in a 36px button, a 19px
/// bell in a 40px one). It is painted in [foreground] via [IconTheme], so
/// call sites only specify the glyph and its size.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.background = AppColors.pageBackground,
    this.foreground = AppColors.textPrimary,
    this.size = 36,
    this.border,
    this.badge = false,
  });

  final Widget icon;
  final VoidCallback onTap;
  final Color background;
  final Color foreground;
  final double size;
  final Color? border;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: background,
            shape: CircleBorder(
              side: border != null
                  ? BorderSide(color: border!)
                  : BorderSide.none,
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Center(
                child: IconTheme(
                  data: IconThemeData(color: foreground),
                  child: icon,
                ),
              ),
            ),
          ),
          if (badge)
            Positioned(
              top: 0,
              right: 1,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.red,
                  shape: BoxShape.circle,
                  border: Border.all(color: background, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Circular initials avatar in a brand header — opens profile & settings.
class HeaderAvatarButton extends StatelessWidget {
  const HeaderAvatarButton({
    super.key,
    required this.initials,
    required this.onTap,
    this.size = 40,
  });

  final String initials;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: CircleBorder(
          side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Text(
              initials,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Solid pill button (primary CTA), optionally with a loading spinner.
class PrimaryPillButton extends StatelessWidget {
  const PrimaryPillButton({
    super.key,
    required this.label,
    this.onPressed,
    this.background = AppColors.forest,
    this.foreground = Colors.white,
    this.loading = false,
    this.height = 52,
    this.fontSize = 12,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final bool loading;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Material(
        color: onPressed == null
            ? background.withValues(alpha: 0.55)
            : background,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          onTap: onPressed,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading) ...[
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(foreground),
                      backgroundColor: foreground.withValues(alpha: 0.3),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: actionLabelStyle(color: foreground, size: fontSize),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined pill button (secondary action).
class OutlinePillButton extends StatelessWidget {
  const OutlinePillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.foreground = AppColors.forest,
    this.borderColor = AppColors.border,
    this.background,
    this.height = 50,
    this.fontSize = 11,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final Color foreground;
  final Color borderColor;

  /// Optional fill. The design keeps the 1px border but washes some of these
  /// pills in [AppColors.goldFill] ("Replace unit", "Request stock", "Sale");
  /// null leaves the button transparent.
  final Color? background;

  final double height;
  final double fontSize;

  /// Optional leading glyph, painted in [foreground] — the design puts a
  /// log-out icon 9px to the left of the "Sign out" label.
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: background,
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              IconTheme(data: IconThemeData(color: foreground), child: icon!),
              const SizedBox(width: 9),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: actionLabelStyle(color: foreground, size: fontSize),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small rounded status badge (created / shipped / delivered / warranty months...).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.tint,
    required this.color,
  });
  final String label;
  final Color tint;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
          color: color,
        ),
      ),
    );
  }
}

/// Red-tinted inline validation/error banner with "!" glyph.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.solid = false});
  final String message;

  /// solid=true mirrors the auth-screen variant on a dark background.
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: solid
            ? AppColors.red.withValues(alpha: 0.2)
            : AppColors.red.withValues(alpha: 0.08),
        border: Border.all(
          color: AppColors.red.withValues(alpha: solid ? 0.5 : 0.35),
        ),
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 1),
            width: 16,
            height: 16,
            decoration: const BoxDecoration(
              color: AppColors.red,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Text(
                '!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                height: 1.45,
                fontWeight: solid ? FontWeight.w400 : FontWeight.w600,
                color: solid ? Colors.white : AppColors.red,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Label-left / value-right detail row, the design's
/// `display:flex;justify-content:space-between` pair. The value is flexible so
/// long values wrap instead of overflowing the row, matching flex behaviour.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.fontSize = 12,
    this.mono = false,
    this.valueColor = AppColors.textPrimary,
    this.labelColor = AppColors.textSecondary,
    this.valueWeight = FontWeight.w700,
  });

  final String label;
  final String value;
  final double fontSize;
  final bool mono;
  final Color valueColor;
  final Color labelColor;
  final FontWeight valueWeight;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: fontSize, color: labelColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: mono
                ? monoStyle(
                    fontSize: fontSize,
                    fontWeight: valueWeight,
                    color: valueColor,
                  )
                : TextStyle(
                    fontSize: fontSize,
                    fontWeight: valueWeight,
                    color: valueColor,
                  ),
          ),
        ),
      ],
    );
  }
}

/// Neutral grey info card used for helper copy ("How ranges work", etc.)
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    this.title,
    required this.body,
    this.background = AppColors.pageBackground,
    this.textColor = AppColors.textSecondary,
  });
  final String? title;
  final String body;
  final Color background;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            EyebrowLabel(title!),
            const SizedBox(height: 6),
          ],
          Text(
            body,
            style: TextStyle(fontSize: 12, color: textColor, height: 1.55),
          ),
        ],
      ),
    );
  }
}

/// Inline flash-message banner (brand green) — mirrors the prototype's `toast` state.
class ToastBanner extends StatelessWidget {
  const ToastBanner({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.forest,
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Centered empty-state block (grey circle + title + subtitle + optional CTA).
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    this.ctaLabel,
    this.onCta,
  });
  final String title;
  final String body;
  final String? ctaLabel;
  final VoidCallback? onCta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 56),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.emptyDot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.55,
            ),
          ),
          if (ctaLabel != null) ...[
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: onCta,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.goldFill,
                minimumSize: const Size(0, 46),
                padding: const EdgeInsets.symmetric(horizontal: 22),
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
              child: Text(
                ctaLabel!,
                style: actionLabelStyle(color: AppColors.forest, size: 11),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Monospace pill chip used for serial numbers.
class SerialChip extends StatelessWidget {
  const SerialChip({
    super.key,
    required this.text,
    this.onTap,
    this.background = AppColors.pageBackground,
    this.foreground = AppColors.textPrimary,
    this.borderColor = const Color(0xFFE7E5EB),
  });

  final String text;
  final VoidCallback? onTap;
  final Color background;
  final Color foreground;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        text,
        style: monoStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: foreground,
        ),
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.pill),
      onTap: onTap,
      child: chip,
    );
  }
}

/// Thin 3-step progress bar used on the sell/replace flows.
class StepProgressBar extends StatelessWidget {
  const StepProgressBar({super.key, required this.fraction});
  final double fraction;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 3,
      child: Row(
        children: [
          Expanded(
            flex: (fraction * 1000).round().clamp(1, 999),
            child: Container(color: AppColors.gold),
          ),
          Expanded(
            flex: (1000 - (fraction * 1000).round()).clamp(1, 999),
            child: Container(color: const Color(0xFFEDEDED)),
          ),
        ],
      ),
    );
  }
}
