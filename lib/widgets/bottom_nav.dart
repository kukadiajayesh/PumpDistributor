import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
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
        children: items.map((item) {
          final active = item.screen == current;
          final color = active ? AppColors.gold : AppColors.tabInactive;
          return Expanded(
            child: InkWell(
              onTap: () => onSelect(item.screen),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      label: item.alertCount > 0
                          ? '${item.label}, ${item.alertCount} waiting'
                          : null,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AppIcon(item.icon, size: 20, color: color),
                          if (item.alertCount > 0)
                            Positioned(
                              top: -7,
                              right: -11,
                              child: Container(
                                // Grows for two digits, stays a circle at one.
                                // Past 9 the exact number stops mattering more
                                // than the tab bar staying legible.
                                constraints: const BoxConstraints(minWidth: 16),
                                height: 16,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.red,
                                  borderRadius: BorderRadius.circular(8),
                                  // Ringed in the bar's own white so the badge
                                  // stays legible against the icon.
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  item.alertCount > 9
                                      ? '9+'
                                      : '${item.alertCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    height: 1,
                                  ),
                                ),
                              ),
                            ),
                        ],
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
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
