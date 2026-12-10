import 'dart:convert';

/// Parsed HydroReap machine pairing QR payload.
final class QrMachinePayload {
  const QrMachinePayload({
    required this.machineId,
    this.suggestedName,
    this.suggestedPond,
  });

  final String machineId;
  final String? suggestedName;
  final String? suggestedPond;

  static final RegExp _idPattern = RegExp(r'^[A-Z0-9_-]{2,32}$');
  static final RegExp _embeddedIdPattern = RegExp(
    r'\b(FH-\d{3,6})\b',
    caseSensitive: false,
  );

  /// Parses plain IDs (`FH-004`), URLs (`.../FH-004` or `?id=FH-004`), or JSON
  /// objects (`{"id": "FH-004", "name": "...", "pond": "..."}`).
  static QrMachinePayload? tryParse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map<String, Object?>) {
          final idValue = (decoded['id'] ?? decoded['machineId'] ?? '')
              .toString()
              .trim()
              .toUpperCase();
          if (_idPattern.hasMatch(idValue)) {
            return QrMachinePayload(
              machineId: idValue,
              suggestedName: decoded['name']?.toString().trim(),
              suggestedPond: decoded['pond']?.toString().trim(),
            );
          }
        }
      } on FormatException {
        return null;
      }
    }

    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme) {
      final queryId = uri.queryParameters['id']?.trim().toUpperCase();
      if (queryId != null && _idPattern.hasMatch(queryId)) {
        return QrMachinePayload(machineId: queryId);
      }
      if (uri.pathSegments.isNotEmpty) {
        final last = uri.pathSegments.last.trim().toUpperCase();
        if (_idPattern.hasMatch(last)) {
          return QrMachinePayload(machineId: last);
        }
      }
    }

    final upper = trimmed.toUpperCase();
    if (_idPattern.hasMatch(upper)) {
      return QrMachinePayload(machineId: upper);
    }

    final embedded = _embeddedIdPattern.firstMatch(trimmed);
    if (embedded != null) {
      return QrMachinePayload(machineId: embedded.group(1)!.toUpperCase());
    }

    return null;
  }
}
