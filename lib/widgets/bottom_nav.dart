import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

/// A raised round action in the middle of the bar, half above it.
class NavCenterAction {
  const NavCenterAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final LucideGlyph icon;
  final String label;
  final VoidCallback onTap;
}

/// Shared bottom tab bar shape for all three roles — 5 tabs, highlighted by
/// the currently active screen id (matches `tabsAdmin/tabsDist/tabsDealer`).
const double _fabSize = 56;

/// How far the floating button's notch cuts down into the bar. Content runs
/// this far under the bar so it shows through the notch, and scrollables add
/// it to their bottom padding so their last row still clears the bar.
const double kNavNotchDepth = _fabSize / 2 + 7;

/// The bar's shape with a round bite out of the top edge, centred, so the
/// floating button sits in a curved cut rather than over a straight edge.
class _NotchedBarPainter extends CustomPainter {
  _NotchedBarPainter({required this.notchRadius});
  final double notchRadius;

  @override
  void paint(Canvas canvas, Size size) {
    // The bite is a circle whose edges blend into the flat top with small
    // curves, so there are no sharp corners where it meets the bar.
    const corner = 16.0;
    const blend = 12.0;
    final theta = math.pi / 6;
    final cx = size.width / 2;
    final r = notchRadius;
    final reach = r / math.cos(theta);
    final shape = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, corner)
      ..arcTo(
        const Rect.fromLTWH(0, 0, corner * 2, corner * 2),
        math.pi,
        math.pi / 2,
        false,
      )
      ..lineTo(cx - reach - blend, 0)
      ..quadraticBezierTo(
        cx - reach,
        0,
        cx - r * math.cos(theta),
        r * math.sin(theta),
      )
      ..arcTo(
        Rect.fromCircle(center: Offset(cx, 0), radius: r),
        math.pi - theta,
        -(math.pi - 2 * theta),
        false,
      )
      ..quadraticBezierTo(cx + reach, 0, cx + reach + blend, 0)
      ..lineTo(size.width - corner, 0)
      ..arcTo(
        Rect.fromLTWH(size.width - corner * 2, 0, corner * 2, corner * 2),
        -math.pi / 2,
        math.pi / 2,
        false,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawShadow(shape, const Color(0x33000000), 6, false);
    canvas.drawPath(shape, Paint()..color = Colors.white);
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.borderLight,
    );
  }

  @override
  bool shouldRepaint(_NotchedBarPainter old) => old.notchRadius != notchRadius;
}

class RoleBottomNav extends StatelessWidget {
  const RoleBottomNav({
    super.key,
    required this.items,
    required this.current,
    required this.onSelect,
    this.center,
  });

  /// Floating action sitting in the middle of the bar; the tabs split around
  /// it, so [items] should hold an even number.
  final NavCenterAction? center;

  /// How far the bar reaches up from the bottom of the safe area, floating
  /// button included, for anything that has to float clear of it.
  static double reach(BuildContext context, {required bool hasCenter}) {
    // Bar padding, tab padding, icon, gap, then the label's line.
    final label = MediaQuery.textScalerOf(context).scale(9) * 1.4;
    return 14 + 12 + 20 + 4 + label + (hasCenter ? _fabSize / 2 : 0);
  }

  final List<NavTabItem> items;
  final String current;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final c = center;
    final mid = items.length ~/ 2;
    final rowContent = Row(
      children: [
        for (final (i, item) in items.indexed) ...[
          if (c != null && i == mid) const Spacer(),
          Expanded(
            child: _NavTab(
              item: item,
              active: item.screen == current,
              onTap: () => onSelect(item.screen),
            ),
          ),
        ],
      ],
    );
    final padding = EdgeInsets.fromLTRB(4, 8, 4, 6 + bottomInset);
    final bar = c == null
        ? Container(
            padding: padding,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.borderLight)),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              boxShadow: AppShadows.navBar,
            ),
            child: rowContent,
          )
        // With a floating button the bar is cut away in a curve around it.
        : CustomPaint(
            painter: _NotchedBarPainter(notchRadius: _fabSize / 2 + 7),
            child: Padding(padding: padding, child: rowContent),
          );
    if (c == null) return bar;

    // The button's top half lives in transparent space reserved above the
    // bar, so it stays inside this widget's bounds and keeps its taps.
    const size = _fabSize;
    // The reserved space above the bar is overhang: it is not part of this
    // widget's layout height, so the screen above it runs down to the bar's
    // own top edge and shows around the button instead of stopping above it.
    return _Overhang(
      overhang: size / 2,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: size / 2),
            child: bar,
          ),
          // Long-press (or hover on web) says what the button is for.
          Tooltip(
            message: c.label,
            preferBelow: false,
            triggerMode: TooltipTriggerMode.longPress,
            child: TapScale(
              child: Material(
                color: AppColors.gold,
                shape: const CircleBorder(),
                elevation: 6,
                shadowColor: AppColors.gold.withValues(alpha: 0.5),
                // Named by the Tooltip above.
                child: Semantics(
                  button: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: c.onTap,
                    child: SizedBox(
                      width: size,
                      height: size,
                      child: Center(
                        child: AppIcon(
                          c.icon,
                          size: 26,
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lays its child out in full but reports a height [overhang] shorter, with
/// the child shifted up so that strip hangs above the box. Taps in the strip
/// still reach the child.
class _Overhang extends SingleChildRenderObjectWidget {
  const _Overhang({required this.overhang, required super.child});
  final double overhang;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOverhang(overhang);

  @override
  void updateRenderObject(BuildContext context, _RenderOverhang renderObject) {
    renderObject.overhang = overhang;
  }
}

class _RenderOverhang extends RenderShiftedBox {
  _RenderOverhang(this._overhang) : super(null);

  double _overhang;
  set overhang(double v) {
    if (v == _overhang) return;
    _overhang = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(
      Size(c.size.width, math.max(0, c.size.height - _overhang)),
    );
    (c.parentData! as BoxParentData).offset = Offset(
      0,
      size.height - c.size.height,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final c = child;
    if (c == null) return false;
    final top = size.height - c.size.height;
    if (!Rect.fromLTWH(
      0,
      top,
      c.size.width,
      c.size.height,
    ).contains(position)) {
      return false;
    }
    if (hitTestChildren(result, position: position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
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
      child: Semantics(
        button: true,
        selected: active,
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

/// Gives [child] [extra] more height than this box has, letting it run under
/// whatever is painted below (the bar's notch). The box itself keeps its
/// size, so layout around it is unchanged.
class ExtendBelow extends SingleChildRenderObjectWidget {
  const ExtendBelow({super.key, required this.extra, required super.child});
  final double extra;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderExtendBelow(extra);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderExtendBelow).extra = extra;
  }
}

class _RenderExtendBelow extends RenderShiftedBox {
  _RenderExtendBelow(this._extra) : super(null);

  double _extra;
  set extra(double v) {
    if (v == _extra) return;
    _extra = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    child?.layout(
      BoxConstraints.tightFor(width: size.width, height: size.height + _extra),
    );
  }
}
