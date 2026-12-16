import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'colors.dart';
import 'typography.dart';

/// Reactive Material 3 ThemeExtension carrying Sprout's semantic tokens.
@immutable
class SproutColorScheme extends ThemeExtension<SproutColorScheme> {
  final Color warmPaper;
  final Color canvas;
  final Color surface;
  final Color elevatedSurface;
  final Color botanicalGreen;
  final Color sage;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color accent;

  const SproutColorScheme({
    required this.warmPaper,
    required this.canvas,
    required this.surface,
    required this.elevatedSurface,
    required this.botanicalGreen,
    required this.sage,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.accent,
  });

  static const light = SproutColorScheme(
    warmPaper: SproutColors.warmPaper,
    canvas: SproutColors.lightCanvas,
    surface: SproutColors.lightSurface,
    elevatedSurface: SproutColors.lightElevatedSurface,
    botanicalGreen: SproutColors.botanicalGreen,
    sage: SproutColors.sage,
    textPrimary: SproutColors.lightPrimaryInk,
    textSecondary: SproutColors.lightSecondaryInk,
    border: SproutColors.subtleBorder,
    accent: SproutColors.sproutGreen,
  );

  static const dark = SproutColorScheme(
    warmPaper: SproutColors.nightCanvas,
    canvas: SproutColors.nightCanvas,
    surface: SproutColors.nightSurface,
    elevatedSurface: SproutColors.nightElevatedSurface,
    botanicalGreen: SproutColors.botanicalGreen,
    sage: SproutColors.sage,
    textPrimary: SproutColors.nightPrimaryInk,
    textSecondary: SproutColors.nightSecondaryInk,
    border: Color(0xFF284031),
    accent: SproutColors.nightAccent,
  );

  @override
  SproutColorScheme copyWith({
    Color? warmPaper,
    Color? canvas,
    Color? surface,
    Color? elevatedSurface,
    Color? botanicalGreen,
    Color? sage,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? accent,
  }) {
    return SproutColorScheme(
      warmPaper: warmPaper ?? this.warmPaper,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      botanicalGreen: botanicalGreen ?? this.botanicalGreen,
      sage: sage ?? this.sage,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      accent: accent ?? this.accent,
    );
  }

  @override
  SproutColorScheme lerp(ThemeExtension<SproutColorScheme>? other, double t) {
    if (other is! SproutColorScheme) return this;
    return SproutColorScheme(
      warmPaper: Color.lerp(warmPaper, other.warmPaper, t)!,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      botanicalGreen: Color.lerp(botanicalGreen, other.botanicalGreen, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
    );
  }
}

extension SproutThemeX on BuildContext {
  SproutColorScheme get sproutColors =>
      Theme.of(this).extension<SproutColorScheme>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? SproutColorScheme.dark
          : SproutColorScheme.light);
}

/// Central Sprout Material 3 theme configurations for Light and Dark modes.
class SproutTheme {
  SproutTheme._();

  static TextTheme _type(SproutColorScheme colors) => TextTheme(
    displaySmall: SproutTypography.display(color: colors.textPrimary),
    headlineLarge: SproutTypography.h1(color: colors.textPrimary),
    headlineMedium: SproutTypography.h2(color: colors.textPrimary),
    headlineSmall: SproutTypography.h3(color: colors.textPrimary),
    titleLarge: SproutTypography.h3(color: colors.textPrimary),
    titleMedium: SproutTypography.bodyBold(color: colors.textPrimary),
    titleSmall: SproutTypography.smallBold(color: colors.textPrimary),
    bodyLarge: SproutTypography.body(color: colors.textPrimary),
    bodyMedium: SproutTypography.small(color: colors.textPrimary),
    bodySmall: SproutTypography.caption(color: colors.textSecondary),
    labelLarge: SproutTypography.button(color: colors.textPrimary),
    labelMedium: SproutTypography.smallBold(color: colors.textSecondary),
    labelSmall: SproutTypography.caption(color: colors.textSecondary),
  );

  /// Light Mode: Warm paper canvas, soft ivory card surfaces, deep botanical forest green brand
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: SproutColors.lightCanvas,
      extensions: const [SproutColorScheme.light],
      textTheme: _type(SproutColorScheme.light),
      colorScheme: ColorScheme.fromSeed(
        seedColor: SproutColors.forestGreen,
        brightness: Brightness.light,
        primary: SproutColors.forestGreen,
        surface: SproutColors.lightSurface,
        onSurface: SproutColors.textPrimary,
        secondary: SproutColors.botanicalGreen,
        outline: SproutColors.subtleBorder,
      ),
      fontFamily: 'Karla',
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SproutPageTransition(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(
            fontFamily: 'Karla',
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: 'Fraunces',
          fontSize: 23,
          fontWeight: FontWeight.w800,
          color: SproutColors.lightPrimaryInk,
        ),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarContrastEnforced: false,
        ),
        iconTheme: IconThemeData(color: SproutColors.lightPrimaryInk),
      ),
      dividerColor: SproutColors.subtleBorder,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: SproutColors.warmPaper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }

  /// Dark Mode: Deep botanical forest canvas, elevated dark green surface, vibrant mint accent
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: SproutColors.nightCanvas,
      extensions: const [SproutColorScheme.dark],
      textTheme: _type(SproutColorScheme.dark),
      colorScheme: ColorScheme.fromSeed(
        seedColor: SproutColors.nightAccent,
        brightness: Brightness.dark,
        primary: SproutColors.nightAccent,
        surface: SproutColors.nightSurface,
        onSurface: SproutColors.nightPrimaryInk,
        secondary: SproutColors.botanicalGreen,
        outline: Color(0xFF284031),
      ),
      fontFamily: 'Karla',
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SproutPageTransition(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(
            fontFamily: 'Karla',
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: 'Fraunces',
          fontSize: 23,
          fontWeight: FontWeight.w800,
          color: SproutColors.nightPrimaryInk,
        ),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.transparent,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarContrastEnforced: false,
        ),
        iconTheme: IconThemeData(color: SproutColors.nightPrimaryInk),
      ),
      iconTheme: const IconThemeData(color: SproutColors.nightPrimaryInk),
      dividerColor: const Color(0xFF284031),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: SproutColors.nightSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }
}

class SproutPageTransition extends PageTransitionsBuilder {
  const SproutPageTransition();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    // Keep the outgoing page attached to the user's horizontal drag.
    return const CupertinoPageTransitionsBuilder().buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
