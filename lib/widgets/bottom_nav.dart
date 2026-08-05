import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';

class NavTabItem {
  const NavTabItem({
    required this.icon,
    required this.label,
    required this.screen,
  });
  final LucideGlyph icon;
  final String label;
  final String screen;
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
          final color = active ? AppColors.cerulean : AppColors.tabInactive;
          return Expanded(
            child: InkWell(
              onTap: () => onSelect(item.screen),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(item.icon, size: 20, color: color),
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
