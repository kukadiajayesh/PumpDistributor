import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens ported 1:1 from the Claude Design prototype
/// (`Pump Warranty App.dc.html`): Vedarya green + brand gold on warm grey,
/// Noto Sans, radii 8/16/30, monospace serials.
///
/// The prototype declares `const NAVY = '#163726', CER = '#8F6415'` — it kept
/// the old variable names after the palette moved from navy/cerulean to
/// green/gold. We use the colours the names describe: [forest] and [gold].
class AppColors {
  AppColors._();

  /// Vedarya green. Primary fills, emphasis text, and the header bar on the
  /// admin flavor. (prototype `NAVY`)
  static const forest = Color(0xFF163726);

  /// Header-bar background. Same as [forest] by default; a `main_*.dart`
  /// entrypoint overrides it once at boot to the running flavor's
  /// [AppFlavorConfig.headerColor] (see `lib/config/app_flavor.dart`) before
  /// `runApp`. Everything else — buttons, icons, full-screen brand surfaces —
  /// keeps using [forest] regardless of flavor.
  static Color header = forest;

  /// Pressed/hover step under [forest].
  static const forestDark = Color(0xFF10281B);

  /// Muted green for secondary label text on light cards.
  static const forestMuted = Color(0xFF3F6B52);

  /// Body text sitting on a gold tint wash.
  static const forestOnTint = Color(0xFF24513A);

  /// Text-safe brand gold: links, eyebrows, active tabs. (prototype `CER`)
  static const gold = Color(0xFF8F6415);

  /// Brand gold as a *fill*. Always pair with [forest] text — this tint is far
  /// too light to carry white.
  static const goldFill = Color(0xFFF1B353);

  /// Hover step for [goldFill] surfaces.
  static const goldFillHover = Color(0xFFF5EBD8);

  /// Warm cream hover wash for white cards and list rows.
  static const cream = Color(0xFFFAF7F1);

  static const green = Color(0xFF2E9F5B);
  static const greenDark = Color(0xFF1F6B3E);
  static const red = Color(0xFFED3835);
  static const redDark = Color(0xFFC22E2B);
  static const orange = Color(0xFFDC693C);
  static const orangeDark = Color(0xFF8A4426);
  static const orangeDark2 = Color(0xFFB4522C);

  static const pageBackground = Color(0xFFF2F0F4);
  static const outerBackground = Color(0xFFE9E7EC);
  static const textPrimary = Color(0xFF353535);
  static const textSecondary = Color(0xFF676767);
  static const textFaint = Color(0xFF999999);
  static const border = Color(0xFFE2E2E2);
  static const borderLight = Color(0xFFE0E0E0);
  static const divider = Color(0xFFEFEFEF);
  static const fieldFill = Color(0xFFF8F8F9);
  static const chipGrey = Color(0xFFDCDCDC);
  static const emptyDot = Color(0xFFE4E4E4);
  static const iconMuted = Color(0xFFBEBEBE);
  static const tabInactive = Color(0xFF9A9A9A);
}

class AppRadii {
  AppRadii._();
  static const sm = 8.0;
  static const md = 16.0;
  static const pill = 30.0;
}

class AppShadows {
  AppShadows._();
  static const card = [
    BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2)),
  ];
  static const cardSoft = [
    BoxShadow(color: Color(0x0F000000), blurRadius: 6, offset: Offset(0, 2)),
  ];
  static const navBar = [
    BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, -2)),
  ];

  /// Gold halo around the nav bar's floating button: a tight ring with a
  /// wider, fainter one behind it.
  static const fabGlow = [
    BoxShadow(color: Color(0x40F1B353), blurRadius: 16, spreadRadius: 1),
    BoxShadow(color: Color(0x66F1B353), blurRadius: 6),
  ];
}

TextStyle monoStyle({
  double fontSize = 14,
  FontWeight fontWeight = FontWeight.w600,
  Color color = AppColors.textPrimary,
  double? letterSpacing,
}) {
  return GoogleFonts.robotoMono(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
  );
}

ThemeData buildAppTheme() {
  final base = GoogleFonts.notoSansTextTheme();
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.pageBackground,
    fontFamily: GoogleFonts.notoSans().fontFamily,
    textTheme: base.apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    ),
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.forest,
      primary: AppColors.forest,
      secondary: AppColors.gold,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    dividerColor: AppColors.divider,
  );
}

/// Eyebrow label style: 9px, 700, wide tracking, uppercase.
TextStyle eyebrowStyle({Color color = AppColors.textSecondary}) => TextStyle(
  fontSize: 9,
  fontWeight: FontWeight.w700,
  letterSpacing: 1.3,
  color: color,
);

/// Uppercase action label used on pill buttons (12px/700/wide tracking).
TextStyle actionLabelStyle({Color color = Colors.white, double size = 12}) =>
    TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.6,
      color: color,
    );
