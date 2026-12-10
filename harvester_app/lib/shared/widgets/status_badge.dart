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
    final (Color bg, Color fg) = switch (tone) {
      StatusTone.success => (
        HydroColors.success.withValues(alpha: 0.14),
        HydroColors.success,
      ),
      StatusTone.warning => (
        HydroColors.warning.withValues(alpha: 0.14),
        HydroColors.warning,
      ),
      StatusTone.error => (
        HydroColors.error.withValues(alpha: 0.14),
        HydroColors.error,
      ),
      StatusTone.demo => (
        HydroColors.demoBadge.withValues(alpha: 0.14),
        HydroColors.demoBadge,
      ),
      StatusTone.neutral => (
        HydroColors.iceSurface.withValues(alpha: 0.6),
        HydroColors.deepNavy,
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
