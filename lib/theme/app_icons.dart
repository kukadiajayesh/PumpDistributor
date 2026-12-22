import 'package:flutter/widgets.dart';

/// Icon geometry ported verbatim from the Claude Design prototype
/// (`Pump Warranty App.dc.html`), which draws every icon as an inline
/// [Lucide](https://lucide.dev) glyph rather than an icon font.
///
/// Each glyph is authored in a 24x24 user-space box and stroked — never
/// filled — with round caps and joins, so [AppIcon] scales the canvas rather
/// than the stroke width, exactly like the SVG `viewBox` does in the browser.
@immutable
class LucideGlyph {
  const LucideGlyph(
    this.name,
    this.paths, {
    this.circles = const <List<double>>[],
  });

  /// Stable identity, used to memoise the parsed [Path].
  final String name;

  /// SVG `d` attributes, copied unmodified from the design.
  final List<String> paths;

  /// `<circle>` elements as `[cx, cy, r]` — Lucide uses these for the
  /// search lens, the suspend ring and the users' head.
  final List<List<double>> circles;
}

/// Every icon the design uses, named after its Lucide source glyph.
///
/// The prototype's offline screen deliberately shows a blank rounded square
/// rather than an icon, so there is no `wifiOff` entry here.
class AppIcons {
  AppIcons._();

  /// Fingerprint sign-in (login screen + profile setting row).
  static const fingerprint = LucideGlyph('fingerprint', <String>[
    'M12 10a2 2 0 0 0-2 2c0 1.02-.1 2.51-.26 4',
    'M14 13.12c0 2.38 0 6.38-1 8.88',
    'M17.29 21.02c.12-.6.43-2.3.5-3.02',
    'M2 12a10 10 0 0 1 18-6',
    'M2 16h.01',
    'M21.8 16c.2-2 .131-5.354 0-6',
    'M5 19.5C5.5 18 6 15 6 12a6 6 0 0 1 .34-2',
    'M8.65 22c.21-.66.45-1.32.57-2',
    'M9 6.8a6 6 0 0 1 9 5.2v2',
  ]);

  /// Face ID, in place of [fingerprint] on phones that unlock by face.
  static const scanFace = LucideGlyph('scanFace', <String>[
    'M3 7V5a2 2 0 0 1 2-2h2',
    'M17 3h2a2 2 0 0 1 2 2v2',
    'M21 17v2a2 2 0 0 1-2 2h-2',
    'M7 21H5a2 2 0 0 1-2-2v-2',
    // Lucide's `s` shorthand written out as `c`, which the parser reads.
    'M8 14c0 0 1.5 2 4 2c2.5 0 4-2 4-2',
    'M9 9h.01',
    'M15 9h.01',
  ]);

  /// Back arrow, used by every header bar.
  static const arrowLeft = LucideGlyph('arrowLeft', <String>[
    'm12 19-7-7 7-7',
    'M19 12H5',
  ]);

  /// Success tick. The design strokes it at 2.2 on hero screens, 2.4 inline.
  static const check = LucideGlyph('check', <String>['M20 6 9 17l-5-5']);

  /// Notifications button in the dashboard headers.
  static const bell = LucideGlyph('bell', <String>[
    'M10.268 21a2 2 0 0 0 3.464 0',
    'M3.262 15.326A1 1 0 0 0 4 17h16a1 1 0 0 0 .74-1.673C19.41 13.956 18 12.499 18 8A6 6 0 0 0 6 8c0 4.499-1.411 5.956-2.738 7.326',
  ]);

  /// Stock transfer / "send to dealer" action.
  static const send = LucideGlyph('send', <String>[
    'M14.536 21.686a.5.5 0 0 0 .937-.024l6.5-19a.496.496 0 0 0-.635-.635l-19 6.5a.5.5 0 0 0-.024.937l7.93 3.18a2 2 0 0 1 1.112 1.11z',
    'm21.854 2.147-10.94 10.939',
  ]);

  /// Add distributor, add dealer, record a sale (the 24px CTA strokes at 2).
  static const plus = LucideGlyph('plus', <String>['M5 12h14', 'M12 5v14']);

  /// Serial trace, warranty check, and the lookup search fields.
  static const search = LucideGlyph(
    'search',
    <String>['m21 21-4.3-4.3'],
    circles: <List<double>>[
      <double>[11.0, 11.0, 8.0],
    ],
  );

  /// Reports / export CSV card.
  static const chartColumn = LucideGlyph('chartColumn', <String>[
    'M3 3v16a2 2 0 0 0 2 2h16',
    'M18 17V9',
    'M13 17V5',
    'M8 17v-3',
  ]);

  /// Trailing affordance on tappable list rows.
  static const chevronRight = LucideGlyph('chevronRight', <String>[
    'm9 18 6-6-6-6',
  ]);

  /// Suspend distributor — the red circular button on the detail screen.
  static const ban = LucideGlyph(
    'ban',
    <String>['m4.9 4.9 14.2 14.2'],
    circles: <List<double>>[
      <double>[12.0, 12.0, 10.0],
    ],
  );

  /// Download a single report row.
  static const arrowDown = LucideGlyph('arrowDown', <String>[
    'M12 5v14',
    'm19 12-7 7-7-7',
  ]);

  /// Stock / network tabs and the dealer "My stock" card.
  static const package = LucideGlyph('package', <String>[
    'm7.5 4.27 9 5.15',
    'M21 8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16Z',
    'm3.3 7 8.7 5 8.7-5',
    'M12 22V12',
  ]);

  /// Invoice photo and damage-evidence upload tiles.
  static const receipt = LucideGlyph('receipt', <String>[
    'M4 2v20l2-1 2 1 2-1 2 1 2-1 2 1 2-1 2 1V2l-2 1-2-1-2 1-2-1-2 1-2-1-2 1Z',
    'M16 8h-6a2 2 0 1 0 0 4h4a2 2 0 1 1 0 4H8',
    'M12 17.5v-11',
  ]);

  /// "Choose from gallery" tile on the transfer invoice attach flow.
  static const image = LucideGlyph(
    'image',
    <String>[
      'M5 3H19A2 2 0 0 1 21 5V19A2 2 0 0 1 19 21H5A2 2 0 0 1 3 19V5A2 2 0 0 1 5 3Z',
      'm21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21',
    ],
    circles: <List<double>>[
      <double>[9.0, 9.0, 2.0],
    ],
  );

  /// Clear an attached file.
  static const close = LucideGlyph('close', <String>[
    'M18 6 6 18',
    'm6 6 12 12',
  ]);

  /// Old serial to new serial, in the instant-replacement flow.
  static const arrowRight = LucideGlyph('arrowRight', <String>[
    'M5 12h14',
    'm12 5 7 7-7 7',
  ]);

  /// Sign out row in profile.
  static const logOut = LucideGlyph('logOut', <String>[
    'm16 17 5-5-5-5',
    'M21 12H9',
    'M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4',
  ]);

  /// Home tab.
  static const house = LucideGlyph('house', <String>[
    'M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8',
    'M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z',
  ]);

  /// Returns tab.
  static const rotateCcw = LucideGlyph('rotateCcw', <String>[
    'M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8',
    'M3 3v5h5',
  ]);

  /// Sales tab.
  static const indianRupee = LucideGlyph('indianRupee', <String>[
    'M6 3h12',
    'M6 8h12',
    'm6 13 8.5 8',
    'M6 13h3',
    'M9 13c6.667 0 6.667-10 0-10',
  ]);

  /// Incoming shipments tab.
  static const inbox = LucideGlyph('inbox', <String>[
    'M22 12h-6l-2 3h-4l-2-3H2',
    'M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z',
  ]);

  /// Dealers tab.
  static const users = LucideGlyph(
    'users',
    <String>[
      'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2',
      'M22 21v-2a4 4 0 0 0-3-3.87',
      'M16 3.13a4 4 0 0 1 0 7.75',
    ],
    circles: <List<double>>[
      <double>[9.0, 7.0, 4.0],
    ],
  );

  /// Filter button on the stock transfers list header.
  static const sliders = LucideGlyph('sliders', <String>[
    'M21 4H14',
    'M10 4H3',
    'M21 12H12',
    'M8 12H3',
    'M21 20H16',
    'M12 20H3',
    'M14 2V6',
    'M8 10V14',
    'M16 18V22',
  ]);

  /// Show a hidden password.
  static const eye = LucideGlyph(
    'eye',
    <String>[
      'M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0',
    ],
    circles: <List<double>>[
      [12, 12, 3],
    ],
  );

  /// Hide a shown password.
  static const eyeOff = LucideGlyph('eyeOff', <String>[
    'M10.733 5.076a10.744 10.744 0 0 1 11.205 6.575 1 1 0 0 1 0 .696 10.747 10.747 0 0 1-1.444 2.49',
    'M14.084 14.158a3 3 0 0 1-4.242-4.242',
    'M17.479 17.499a10.75 10.75 0 0 1-15.417-5.151 1 1 0 0 1 0-.696 10.75 10.75 0 0 1 4.446-5.143',
    'M2 2L22 22',
  ]);
}

/// Renders a [LucideGlyph] at [size] logical pixels.
///
/// Drop-in replacement for [Icon]: when [color] is omitted the surrounding
/// [IconTheme] supplies it, so this composes with the existing widgets that
/// tint their icons by state.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.glyph, {
    super.key,
    this.size = 20,
    this.color,
    this.strokeWidth = 1.5,
  });

  final LucideGlyph glyph;
  final double size;
  final Color? color;

  /// Stroke width in the glyph's own 24x24 space, matching the design's
  /// `stroke-width`. Scales with [size], as it does in SVG.
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final resolved =
        color ?? IconTheme.of(context).color ?? const Color(0xFF353535);
    // Centre-then-size, the same shape [Icon] uses: a parent that hands down
    // tight constraints (a fixed-size Container, say) grows the Align rather
    // than the glyph, so `size` always means what it says.
    return Center(
      widthFactor: 1.0,
      heightFactor: 1.0,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _GlyphPainter(glyph, resolved, strokeWidth),
          isComplex: false,
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, this.strokeWidth);

  final LucideGlyph glyph;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    // Scaling the canvas (rather than the path) also scales the stroke,
    // which is what `viewBox` + `stroke-width` do together in SVG.
    canvas.save();
    canvas.scale(size.shortestSide / 24.0);
    canvas.drawPath(
      _glyphPath(glyph),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.strokeWidth != strokeWidth;
}

// ---------------------------------------------------------------------------
// SVG path -> Path
// ---------------------------------------------------------------------------

final _pathCache = <String, Path>{};

Path _glyphPath(LucideGlyph glyph) => _pathCache.putIfAbsent(glyph.name, () {
  final path = Path();
  for (final d in glyph.paths) {
    _appendSvgPath(path, d);
  }
  for (final c in glyph.circles) {
    path.addOval(Rect.fromCircle(center: Offset(c[0], c[1]), radius: c[2]));
  }
  return path;
});

/// Bounds of [glyph]'s parsed geometry, in its own 24x24 space.
///
/// Conservative: curve control points may push it slightly past the true ink.
@visibleForTesting
Rect debugGlyphBounds(LucideGlyph glyph) => _glyphPath(glyph).getBounds();

/// Appends one SVG `d` string to [path].
///
/// Covers the command set Lucide emits — `M/L/H/V/C/A/Z` and their relative
/// forms. Exponent notation is not supported (and never appears in the
/// design), so a letter is always safe to read as a command.
void _appendSvgPath(Path path, String d) {
  final s = _PathScanner(d);
  double cx = 0, cy = 0, startX = 0, startY = 0;
  String? cmd;

  while (!s.atEnd) {
    if (s.atCommand) {
      cmd = s.readCommand();
    } else if (cmd == null) {
      return; // Malformed: coordinates before any command.
    } else if (cmd == 'M') {
      cmd = 'L'; // Repeated pairs after a moveto are implicit linetos.
    } else if (cmd == 'm') {
      cmd = 'l';
    }

    switch (cmd) {
      case 'M':
        cx = s.readNumber();
        cy = s.readNumber();
        path.moveTo(cx, cy);
        startX = cx;
        startY = cy;
      case 'm':
        cx += s.readNumber();
        cy += s.readNumber();
        path.moveTo(cx, cy);
        startX = cx;
        startY = cy;
      case 'L':
        cx = s.readNumber();
        cy = s.readNumber();
        path.lineTo(cx, cy);
      case 'l':
        cx += s.readNumber();
        cy += s.readNumber();
        path.lineTo(cx, cy);
      case 'H':
        cx = s.readNumber();
        path.lineTo(cx, cy);
      case 'h':
        cx += s.readNumber();
        path.lineTo(cx, cy);
      case 'V':
        cy = s.readNumber();
        path.lineTo(cx, cy);
      case 'v':
        cy += s.readNumber();
        path.lineTo(cx, cy);
      case 'C':
        final x1 = s.readNumber(), y1 = s.readNumber();
        final x2 = s.readNumber(), y2 = s.readNumber();
        cx = s.readNumber();
        cy = s.readNumber();
        path.cubicTo(x1, y1, x2, y2, cx, cy);
      case 'c':
        final x1 = cx + s.readNumber(), y1 = cy + s.readNumber();
        final x2 = cx + s.readNumber(), y2 = cy + s.readNumber();
        final ex = cx + s.readNumber(), ey = cy + s.readNumber();
        path.cubicTo(x1, y1, x2, y2, ex, ey);
        cx = ex;
        cy = ey;
      case 'A' || 'a':
        final rx = s.readNumber(), ry = s.readNumber();
        final rotation = s.readNumber();
        final largeArc = s.readFlag(), sweep = s.readFlag();
        var ex = s.readNumber(), ey = s.readNumber();
        if (cmd == 'a') {
          ex += cx;
          ey += cy;
        }
        path.arcToPoint(
          Offset(ex, ey),
          radius: Radius.elliptical(rx, ry),
          rotation: rotation,
          largeArc: largeArc,
          // SVG's sweep flag is a clockwise flag.
          clockwise: sweep,
        );
        cx = ex;
        cy = ey;
      case 'Z' || 'z':
        path.close();
        cx = startX;
        cy = startY;
      default:
        return; // Unsupported command; stop rather than mis-draw.
    }
  }
}

class _PathScanner {
  _PathScanner(this._src);

  final String _src;
  int _i = 0;

  void _skipSeparators() {
    while (_i < _src.length) {
      final c = _src.codeUnitAt(_i);
      // space, comma, tab, LF, CR
      if (c == 0x20 || c == 0x2C || c == 0x09 || c == 0x0A || c == 0x0D) {
        _i++;
      } else {
        break;
      }
    }
  }

  bool get atEnd {
    _skipSeparators();
    return _i >= _src.length;
  }

  bool get atCommand {
    _skipSeparators();
    if (_i >= _src.length) return false;
    final c = _src.codeUnitAt(_i);
    return (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A);
  }

  String readCommand() {
    _skipSeparators();
    return _src[_i++];
  }

  /// Arc flags are exactly one character and may abut the next number.
  bool readFlag() {
    _skipSeparators();
    return _src[_i++] == '1';
  }

  double readNumber() {
    _skipSeparators();
    final start = _i;
    if (_i < _src.length && (_src[_i] == '-' || _src[_i] == '+')) _i++;
    while (_i < _src.length && _isDigit(_src.codeUnitAt(_i))) {
      _i++;
    }
    if (_i < _src.length && _src[_i] == '.') {
      _i++;
      while (_i < _src.length && _isDigit(_src.codeUnitAt(_i))) {
        _i++;
      }
    }
    var text = _src.substring(start, _i);
    // Lucide writes `.5` and `-.024`; double.parse wants a leading digit.
    if (text.startsWith('.')) {
      text = '0$text';
    } else if (text.startsWith('-.')) {
      text = '-0.${text.substring(2)}';
    } else if (text.startsWith('+.')) {
      text = '0.${text.substring(2)}';
    }
    return double.parse(text);
  }

  static bool _isDigit(int c) => c >= 0x30 && c <= 0x39;
}
