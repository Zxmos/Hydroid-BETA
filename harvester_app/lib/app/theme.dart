import 'package:flutter/material.dart';

/// HydroReap Material 3 design tokens and accessible semantic colors.
abstract final class HydroColors {
  static const Color iceSurface = Color(0xFFC5D4E8);
  static const Color slateAccent = Color(0xFF7186A8);
  static const Color deepNavy = Color(0xFF29344D);

  static const Color canvasLight = Color(0xFFF4F7FB);
  static const Color cardLight = Colors.white;
  static const Color textPrimary = Color(0xFF161D2C);
  static const Color textMuted = Color(0xFF475569);

  static const Color success = Color(0xFF15803D);
  static const Color warning = Color(0xFFB45309);
  static const Color error = Color(0xFFB91C1C);
  static const Color demoBadge = Color(0xFF6D28D9);
}

ThemeData buildHydroReapTheme() {
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: HydroColors.deepNavy,
        brightness: Brightness.light,
      ).copyWith(
        primary: HydroColors.deepNavy,
        onPrimary: Colors.white,
        primaryContainer: HydroColors.iceSurface,
        onPrimaryContainer: HydroColors.deepNavy,
        secondary: HydroColors.slateAccent,
        onSecondary: Colors.white,
        surface: HydroColors.canvasLight,
        onSurface: HydroColors.textPrimary,
        surfaceContainerHighest: HydroColors.iceSurface.withValues(alpha: 0.45),
        error: HydroColors.error,
        onError: Colors.white,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: HydroColors.canvasLight,
    appBarTheme: const AppBarTheme(
      backgroundColor: HydroColors.deepNavy,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: HydroColors.cardLight,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: HydroColors.iceSurface),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: HydroColors.iceSurface),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: HydroColors.iceSurface),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: HydroColors.deepNavy, width: 1.8),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
