import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Accessible pill badge indicating machine or simulator status.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
  });

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (Color bg, Color fg) = switch (tone) {
      StatusTone.success => (
        isDark
            ? HydroColors.steelBlue.withValues(alpha: 0.35)
            : HydroColors.moonBlue,
        isDark ? HydroColors.moonBlue : HydroColors.midnightNavy,
      ),
      StatusTone.warning => (
        isDark
            ? HydroColors.steelBlue.withValues(alpha: 0.24)
            : HydroColors.moonBlue,
        isDark ? HydroColors.moonBlue : HydroColors.midnightNavy,
      ),
      StatusTone.error => (
        isDark
            ? colorScheme.error.withValues(alpha: 0.14)
            : HydroColors.moonBlue,
        isDark ? colorScheme.error : HydroColors.errorStrong,
      ),
      StatusTone.demo => (
        isDark
            ? HydroColors.steelBlue.withValues(alpha: 0.35)
            : HydroColors.moonBlue,
        isDark ? HydroColors.moonBlue : HydroColors.midnightNavy,
      ),
      StatusTone.neutral => (
        colorScheme.surfaceContainerHighest,
        colorScheme.onSurface,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

enum StatusTone { success, warning, error, demo, neutral }
