import 'package:flutter/material.dart';

import 'colors.dart';

class SproutTypography {
  static const symbols = [
    'Segoe UI Emoji',
    'Noto Color Emoji',
    'Apple Color Emoji',
  ];
  // ---------------------------------------------------------------------------
  // Display / Editorial Serif (Fraunces)
  // ---------------------------------------------------------------------------
  static TextStyle display({Color? color}) => TextStyle(
    fontFamily: 'Fraunces',
    fontSize: 38,
    height: 42 / 38,
    fontWeight: FontWeight.w700,
    color: color ?? SproutColors.primaryInk,
    letterSpacing: -1.1,
  );

  static TextStyle h1({Color? color}) => TextStyle(
    fontFamily: 'Fraunces',
    fontSize: 27,
    height: 33 / 27,
    fontWeight: FontWeight.w700,
    color: color ?? SproutColors.primaryInk,
    letterSpacing: -0.75,
  );

  static TextStyle h2({Color? color}) => TextStyle(
    fontFamily: 'Fraunces',
    fontSize: 22,
    height: 28 / 22,
    letterSpacing: -0.55,
    fontWeight: FontWeight.w800,
    color: color ?? SproutColors.primaryInk,
  );

  static TextStyle h3({Color? color}) => TextStyle(
    fontFamily: 'Fraunces',
    fontSize: 19,
    height: 24 / 19,
    fontWeight: FontWeight.w600,
    color: color ?? SproutColors.primaryInk,
  );

  /// Editorial terracotta heading for special food modules (e.g. "Recent Cooks")
  static TextStyle editorialH2({Color? color}) => TextStyle(
    fontFamily: 'Fraunces',
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w700,
    color:
        color ??
        (SproutColors.isDarkMode
            ? SproutColors.carrot
            : SproutColors.terracotta),
  );

  static TextStyle editorialH3({Color? color}) => TextStyle(
    fontFamily: 'Fraunces',
    fontSize: 19,
    height: 24 / 19,
    fontWeight: FontWeight.w700,
    color:
        color ??
        (SproutColors.isDarkMode
            ? SproutColors.carrot
            : SproutColors.terracotta),
  );

  // Golden Metallic Heading styles (for warm shimmer banners)
  static TextStyle metallicDisplay({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
  }) => TextStyle(
    fontFamily: 'Fraunces',
    fontSize: fontSize ?? 38,
    height: 42 / 38,
    fontWeight: fontWeight,
    letterSpacing: -1.1,
    color: SproutColors.isDarkMode
        ? SproutColors.metallicGoldBase
        : SproutColors.primaryInk,
  );

  static TextStyle metallicH1({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
  }) => TextStyle(
    fontFamily: 'Fraunces',
    fontSize: fontSize ?? 30,
    height: 36 / 30,
    fontWeight: fontWeight,
    letterSpacing: -0.75,
    color: SproutColors.isDarkMode
        ? SproutColors.metallicGoldBase
        : SproutColors.primaryInk,
  );

  static TextStyle metallicH2({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w600,
  }) => TextStyle(
    fontFamily: 'Fraunces',
    fontSize: fontSize ?? 24,
    height: 30 / 24,
    fontWeight: fontWeight,
    color: SproutColors.isDarkMode
        ? SproutColors.metallicGoldBase
        : SproutColors.primaryInk,
  );

  // ---------------------------------------------------------------------------
  // Body / UI (Karla)
  // ---------------------------------------------------------------------------
  static TextStyle body({
    Color? color,
    FontWeight fontWeight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: 'Karla',
    fontSize: 16,
    height: 24 / 16,
    fontWeight: fontWeight,
    color: color ?? SproutColors.primaryInk,
  );

  static TextStyle bodyBold({Color? color}) => TextStyle(
    fontFamily: 'Karla',
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w700,
    color: color ?? SproutColors.primaryInk,
  );

  static TextStyle small({
    Color? color,
    FontWeight fontWeight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: 'Karla',
    fontSize: 14,
    height: 20 / 14,
    fontWeight: fontWeight,
    color: color ?? SproutColors.secondaryInk,
  );

  static TextStyle smallBold({Color? color}) => TextStyle(
    fontFamily: 'Karla',
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    color: color ?? SproutColors.primaryInk,
  );

  static TextStyle caption({
    Color? color,
    FontWeight fontWeight = FontWeight.w500,
  }) => TextStyle(
    fontFamily: 'Karla',
    fontSize: 13,
    height: 18 / 13,
    fontWeight: fontWeight,
    color: color ?? SproutColors.secondaryInk,
  );

  static TextStyle button({
    Color? color,
    FontWeight fontWeight = FontWeight.w700,
  }) => TextStyle(
    fontFamily: 'Karla',
    fontFamilyFallback: symbols,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: fontWeight,
    color: color ?? Colors.white,
    letterSpacing: 0.1,
  );

  // ---------------------------------------------------------------------------
  // Handwritten / Display Accent (Kalam)
  // ---------------------------------------------------------------------------
  static TextStyle handwritten({
    double fontSize = 24,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? height,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: 'Kalam',
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color ?? SproutColors.primaryInk,
    height: height,
    letterSpacing: letterSpacing,
  );
}
