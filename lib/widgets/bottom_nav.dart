import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import '../theme/app_motion.dart';
import '../theme/app_theme.dart';

class NavTabItem {
  const NavTabItem({
    required this.icon,
    required this.label,
    required this.screen,
    this.alertCount = 0,
  });
  final LucideGlyph icon;
  final String label;
  final String screen;

  /// How many items in that section are waiting on this user — transfers to
  /// confirm, escalations to resolve. Zero shows nothing.
  final int alertCount;
}

/// Shared bottom tab bar shape for all three roles — 5 tabs, highlighted by
/// the currently active screen id (matches `tabsAdmin/tabsDist/tabsDealer`).
class RoleBottomNav extends StatelessWidget {
  const RoleBottomNav({
    super.key,
    required this.items,
    required this.current,
    required this.onSelect,
  });

  final List<NavTabItem> items;
  final String current;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(4, 8, 4, 6 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.borderLight)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: AppShadows.navBar,
      ),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: _NavTab(
                item: item,
                active: item.screen == current,
                onTap: () => onSelect(item.screen),
              ),
            ),
        ],
      ),
    );
  }
}

/// One tab. The active/inactive change is animated rather than switched: the
/// screen behind it is cross-fading over the same beat, and a tab bar that
/// repaints instantly underneath that reads as two unrelated events.
class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.item,
    required this.active,
    required this.onTap,
  });

  final NavTabItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TapScale(
      scale: 0.92,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: active ? 1.0 : 0.0),
            duration: AppDurations.base,
            curve: AppCurves.standard,
            builder: (context, t, _) {
              final color = Color.lerp(
                AppColors.tabInactive,
                AppColors.gold,
                t,
              )!;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    label: item.alertCount > 0
                        ? '${item.label}, ${item.alertCount} waiting'
                        : null,
                    child: Transform.translate(
                      // The selected tab lifts very slightly towards its label.
                      offset: Offset(0, -1.5 * t),
                      child: Transform.scale(
                        scale: 1 + 0.08 * t,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            AppIcon(item.icon, size: 20, color: color),
                            if (item.alertCount > 0)
                              Positioned(
                                top: -7,
                                right: -11,
                                child: _AlertBadge(count: item.alertCount),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: color,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The waiting-work count on a tab. Pops in when the first item lands, so work
/// arriving while the user is elsewhere in the app announces itself.
///
/// Only built when there is something to show — an always-present badge scaled
/// to nothing would still put its "0" in the widget tree, where anything
/// reading the screen would find it.
class _AlertBadge extends StatelessWidget {
  const _AlertBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: AppDurations.base,
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        // Grows for two digits, stays a circle at one. Past 9 the exact
        // number stops mattering more than the tab bar staying legible.
        constraints: const BoxConstraints(minWidth: 16),
        height: 16,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.red,
          borderRadius: BorderRadius.circular(8),
          // Ringed in the bar's own white so the badge stays legible against
          // the icon.
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: Text(
          count > 9 ? '9+' : '$count',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}
