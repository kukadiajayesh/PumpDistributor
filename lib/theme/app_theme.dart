import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens ported 1:1 from the Claude Design prototype
/// (`Pump Warranty App.dc.html`): navy + cerulean on warm grey,
/// Noto Sans, radii 8/16/30, monospace serials.
class AppColors {
  AppColors._();

  static const navy = Color(0xFF094275);
  static const navyDark = Color(0xFF034885);
  static const cerulean = Color(0xFF0071D3);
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
      seedColor: AppColors.navy,
      primary: AppColors.navy,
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
