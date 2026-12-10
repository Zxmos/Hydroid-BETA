/// Audit log entry for machine pairing and operator events.
final class UsageHistoryEntry {
  const UsageHistoryEntry({
    required this.id,
    required this.machineId,
    required this.machineName,
    required this.action,
    required this.details,
    required this.timestamp,
  });

  final int id;
  final String machineId;
  final String machineName;
  final String action;
  final String details;
  final String timestamp;

  factory UsageHistoryEntry.fromJson(Map<String, Object?> json) {
    return UsageHistoryEntry(
      id: (json['id'] as num?)?.toInt() ?? 0,
      machineId: (json['machineId'] ?? json['machine_id'] ?? 'FH-000')
          .toString(),
      machineName: (json['machineName'] ?? json['machine_name'] ?? 'Harvester')
          .toString(),
      action: (json['action'] ?? 'Action').toString(),
      details: (json['details'] ?? '').toString(),
      timestamp: (json['timestamp'] ?? '').toString(),
    );
  }
}
