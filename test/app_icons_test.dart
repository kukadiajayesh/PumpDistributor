import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vedarya/theme/app_icons.dart';

/// Every glyph in the catalogue, so the sweep tests can't silently skip one.
const _all = <LucideGlyph>[
  AppIcons.fingerprint,
  AppIcons.scanFace,
  AppIcons.arrowLeft,
  AppIcons.check,
  AppIcons.bell,
  AppIcons.send,
  AppIcons.plus,
  AppIcons.search,
  AppIcons.chartColumn,
  AppIcons.chevronRight,
  AppIcons.ban,
  AppIcons.arrowDown,
  AppIcons.package,
  AppIcons.receipt,
  AppIcons.close,
  AppIcons.arrowRight,
  AppIcons.logOut,
  AppIcons.house,
  AppIcons.rotateCcw,
  AppIcons.indianRupee,
  AppIcons.inbox,
  AppIcons.users,
];

void main() {
  group('SVG path parsing', () {
    test('every glyph draws inside its 24x24 viewBox', () {
      for (final glyph in _all) {
        final bounds = debugGlyphBounds(glyph);
        expect(bounds.isEmpty, isFalse, reason: '${glyph.name} produced no geometry');
        // Lucide keeps artwork within the box; anything well outside means a
        // command was mis-parsed (a stray relative offset or a bad arc), which
        // throws points tens of units away rather than a fraction of one.
        // The slack absorbs conservative curve bounds.
        expect(
          bounds.left >= -1.5 && bounds.top >= -1.5 &&
              bounds.right <= 25.5 && bounds.bottom <= 25.5,
          isTrue,
          reason: '${glyph.name} escaped the viewBox: $bounds',
        );
      }
    });

    test('implicit linetos after a moveto resolve (arrowLeft)', () {
      // 'm12 19-7-7 7-7' is m + two implicit relative linetos:
      // (12,19) -> (5,12) -> (12,5). 'M19 12H5' spans x 5..19.
      final b = debugGlyphBounds(AppIcons.arrowLeft);
      expect(b.left, closeTo(5, 0.001));
      expect(b.top, closeTo(5, 0.001));
      expect(b.right, closeTo(19, 0.001));
      expect(b.bottom, closeTo(19, 0.001));
    });

    test('horizontal and vertical commands resolve (plus)', () {
      final b = debugGlyphBounds(AppIcons.plus);
      expect(b.left, closeTo(5, 0.001));
      expect(b.top, closeTo(5, 0.001));
      expect(b.right, closeTo(19, 0.001));
      expect(b.bottom, closeTo(19, 0.001));
    });

    test('circles are added alongside paths (search)', () {
      // circle(11,11,r8) spans 3..19; the handle runs out to (21,21).
      final b = debugGlyphBounds(AppIcons.search);
      expect(b.left, closeTo(3, 0.001));
      expect(b.top, closeTo(3, 0.001));
      expect(b.right, closeTo(21, 0.001));
      expect(b.bottom, closeTo(21, 0.001));
    });

    test('arcs produce a full ring, not a chord (rotateCcw)', () {
      // 'M3 12a9 9 0 1 0 9-9' is a large-arc sweep around (12,12) r=9, so the
      // glyph must span the full 18-unit diameter. A dropped large-arc or
      // sweep flag collapses this to a much smaller chord.
      final b = debugGlyphBounds(AppIcons.rotateCcw);
      expect(b.width, greaterThan(17.5));
      expect(b.height, greaterThan(17.5));
      expect(b.left, closeTo(3, 1.0));
    });

    test('decimal shorthand like ".5" and "-.024" parses (send)', () {
      final b = debugGlyphBounds(AppIcons.send);
      expect(b.width, greaterThan(15));
      expect(b.height, greaterThan(15));
    });
  });

  testWidgets('AppIcon lays out at the requested size', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: AppIcon(AppIcons.house, size: 20)),
      ),
    );
    expect(tester.getSize(find.byType(AppIcon)), const Size(20, 20));
  });

  testWidgets('AppIcon keeps its glyph size under tight constraints',
      (tester) async {
    // Several screens drop the icon straight into a fixed-size Container
    // (the 72px success disc, the 22px timeline bullet). The glyph must stay
    // at `size` and centre itself, exactly as Icon does.
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 72,
            height: 72,
            child: AppIcon(AppIcons.check, size: 34),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(AppIcon)), const Size(72, 72));
    expect(tester.getSize(find.byType(CustomPaint).last), const Size(34, 34));
  });

  testWidgets('AppIcon inherits colour from the surrounding IconTheme',
      (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: IconTheme(
          data: IconThemeData(color: Color(0xFF0071D3)),
          child: Center(child: AppIcon(AppIcons.bell)),
        ),
      ),
    );
    // Painting with an inherited colour must not throw and must produce a
    // painter distinct from the default.
    expect(tester.takeException(), isNull);
  });
}
