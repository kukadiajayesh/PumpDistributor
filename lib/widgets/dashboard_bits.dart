import 'package:flutter/material.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'org_avatar.dart';

/// Small stat tile ("Sales this month · 1,248 · ▲12%") used on dashboards.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.delta,
    this.deltaColor = AppColors.green,
  });
  final String label;
  final String value;
  final String? delta;
  final Color deltaColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EyebrowLabel(label),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: AppColors.forest,
              ),
            ),
            const SizedBox(height: 2),
            if (delta != null)
              Text(
                delta!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: deltaColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 2x2 (or single) quick-action card with an icon badge, title and subtitle.
class QuickActionCard extends StatelessWidget {
  const QuickActionCard({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Widget icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TapScale(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadii.md),
          boxShadow: AppShadows.cardSoft,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.md),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: Center(
                      child: IconTheme(
                        data: IconThemeData(color: iconColor),
                        child: icon,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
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
          ),
        ),
      ),
    );
  }
}

/// Two-column quick-action grid. Mirrors the design's
/// `grid-template-columns:1fr 1fr`: cells in a row share the tallest card's
/// height and the row grows with its content, rather than being pinned to a
/// fixed aspect ratio that clips longer subtitles.
class QuickActionGrid extends StatelessWidget {
  const QuickActionGrid({super.key, required this.cards, this.spacing = 12});

  final List<Widget> cards;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += 2) {
      if (i > 0) rows.add(SizedBox(height: spacing));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cards[i]),
              SizedBox(width: spacing),
              Expanded(
                child: i + 1 < cards.length
                    ? cards[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

/// Colored square with initials — used for distributor/dealer avatars.
class InitialsBadge extends StatelessWidget {
  const InitialsBadge({
    super.key,
    required this.text,
    this.size = 42,
    this.background = const Color(0x1A8F6415),
    this.foreground = AppColors.forest,
    this.imagePath,
    this.expandable = true,
  });
  final String text;

  /// Tap the picture to see it full screen. Off where the badge is itself the
  /// button for something else.
  final bool expandable;

  /// The org's profile picture, when it has one; the initials stand in until
  /// it loads and whenever there is none.
  final String? imagePath;
  final double size;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final badge = _badge();
    if (imagePath == null || imagePath!.isEmpty) return badge;
    return SizedBox(
      width: size,
      height: size,
      child: AvatarPhoto(
        path: imagePath,
        fallback: badge,
        radius: AppRadii.sm,
        expandable: expandable,
      ),
    );
  }

  Widget _badge() {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: TextStyle(
          fontSize: size > 38 ? 13 : 11,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}

/// A tappable full-width row inside a white card list (distributor rows,
/// transfer rows, dealer rows...). [trailing] defaults to a chevron.
class CardListRow extends StatelessWidget {
  const CardListRow({
    super.key,
    required this.child,
    this.onTap,
    this.showDivider = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider)),
            )
          : null,
      child: child,
    );
    if (onTap == null) return content;
    return TapScale(
      // Rows sit shoulder to shoulder inside one card, so they dip less than a
      // standalone card would — enough to answer the finger, not enough to
      // open a gap against the row above.
      scale: 0.985,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

/// A single notification row (dot + title + body + timestamp).
class NotifRow extends StatelessWidget {
  const NotifRow({
    super.key,
    required this.title,
    required this.body,
    required this.when,
    required this.dot,
    this.onTap,
  });
  final String title;
  final String body;
  final String when;
  final Color dot;

  /// Opens what the notification is about; null when it links nowhere.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6),
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  when,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textFaint,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: MouseRegion(cursor: SystemMouseCursors.click, child: card),
    );
  }
}
