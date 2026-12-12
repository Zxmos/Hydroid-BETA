import 'package:flutter/material.dart';

abstract final class HydroColors {
  static const Color moonBlue = Color(0xFFC5D4E8);
  static const Color primaryText = Color(0xFFF4F7FC);
  static const Color secondaryText = moonBlue;
  static const Color steelBlue = Color(0xFF7186A8);
  static const Color midnightNavy = Color(0xFF29344D);
  static const Color panelNavy = Color(0xFF202A41);
  static const Color success = Color(0xFF80BFAE);
  static const Color warning = Color(0xFFE0BD78);
  static const Color error = Color(0xFFE57486);
  static const Color errorStrong = Color(0xFF922B43);
  static const Color demoBadge = steelBlue;
}

ThemeData buildHydroReapTheme() {
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: HydroColors.steelBlue,
        brightness: Brightness.light,
      ).copyWith(
        primary: HydroColors.midnightNavy,
        onPrimary: HydroColors.moonBlue,
        secondary: HydroColors.steelBlue,
        onSecondary: HydroColors.midnightNavy,
        surface: Colors.white,
        onSurface: HydroColors.midnightNavy,
        error: HydroColors.error,
        onError: HydroColors.midnightNavy,
        primaryContainer: HydroColors.moonBlue,
        onPrimaryContainer: HydroColors.midnightNavy,
        secondaryContainer: HydroColors.moonBlue,
        onSecondaryContainer: HydroColors.midnightNavy,
        surfaceContainerHighest: HydroColors.moonBlue,
      );

  return _buildTheme(
    colorScheme,
    scaffoldBackground: HydroColors.moonBlue,
    cardColor: Colors.white,
    cardBorder: HydroColors.steelBlue.withValues(alpha: 0.45),
    inputFill: Colors.white,
    appBarBackground: HydroColors.midnightNavy,
    appBarForeground: HydroColors.moonBlue,
    buttonBackground: HydroColors.midnightNavy,
    buttonForeground: HydroColors.moonBlue,
  );
}

ThemeData buildHydroReapDarkTheme() {
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: HydroColors.steelBlue,
        brightness: Brightness.dark,
      ).copyWith(
        primary: HydroColors.steelBlue,
        onPrimary: HydroColors.midnightNavy,
        secondary: HydroColors.moonBlue,
        onSecondary: HydroColors.midnightNavy,
        surface: HydroColors.panelNavy,
        onSurface: HydroColors.primaryText,
        error: HydroColors.error,
        onError: HydroColors.midnightNavy,
        primaryContainer: HydroColors.steelBlue,
        onPrimaryContainer: HydroColors.midnightNavy,
        secondaryContainer: HydroColors.midnightNavy,
        onSecondaryContainer: HydroColors.primaryText,
        surfaceContainerHighest: HydroColors.midnightNavy,
      );

  return _buildTheme(
    colorScheme,
    scaffoldBackground: HydroColors.midnightNavy,
    cardColor: HydroColors.panelNavy,
    cardBorder: HydroColors.steelBlue.withValues(alpha: 0.38),
    inputFill: HydroColors.midnightNavy,
    appBarBackground: HydroColors.midnightNavy,
    appBarForeground: HydroColors.primaryText,
    buttonBackground: HydroColors.moonBlue,
    buttonForeground: HydroColors.midnightNavy,
  );
}

ThemeData _buildTheme(
  ColorScheme colorScheme, {
  required Color scaffoldBackground,
  required Color cardColor,
  required Color cardBorder,
  required Color inputFill,
  required Color appBarBackground,
  required Color appBarForeground,
  required Color buttonBackground,
  required Color buttonForeground,
}) {
  final baseTextTheme = colorScheme.brightness == Brightness.dark
      ? Typography.material2021().white
      : Typography.material2021().black;
  final textTheme = baseTextTheme.apply(
    bodyColor: colorScheme.onSurface,
    displayColor: colorScheme.onSurface,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: scaffoldBackground,
    appBarTheme: AppBarTheme(
      backgroundColor: appBarBackground,
      foregroundColor: appBarForeground,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: cardColor,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: cardBorder),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.secondary, width: 1.8),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: buttonBackground,
        foregroundColor: buttonForeground,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.onSurface,
        minimumSize: const Size(48, 48),
        side: BorderSide(color: cardBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardColor,
      indicatorColor: HydroColors.steelBlue,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(color: colorScheme.onSurface),
      ),
    ),
  );
}
