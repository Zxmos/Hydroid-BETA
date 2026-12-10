/// Paired HydroReap harvester record synchronized with the backend.
final class HarvesterMachine {
  const HarvesterMachine({
    required this.id,
    required this.name,
    required this.pond,
    required this.status,
    required this.battery,
    required this.signal,
    required this.depth,
    required this.waterTemp,
    required this.harvestedKg,
    required this.firmware,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String pond;
  final String status;
  final double battery;
  final String signal;
  final double depth;
  final double waterTemp;
  final double harvestedKg;
  final String firmware;
  final DateTime? updatedAt;

  factory HarvesterMachine.fromJson(Map<String, Object?> json) {
    final updatedAtRaw = json['updatedAt'] as String?;
    return HarvesterMachine(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? json['id'] ?? 'Harvester').toString(),
      pond: (json['pond'] ?? 'Pond Sector').toString(),
      status: (json['status'] ?? 'Standby').toString(),
      battery: ((json['battery'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 100.0),
      signal: (json['signal'] ?? 'Unknown').toString(),
      depth: (json['depth'] as num?)?.toDouble() ?? 0.0,
      waterTemp: (json['waterTemp'] as num?)?.toDouble() ?? 0.0,
      harvestedKg: (json['harvestedKg'] as num?)?.toDouble() ?? 0.0,
      firmware: (json['firmware'] ?? 'v4.2.1').toString(),
      updatedAt: updatedAtRaw != null ? DateTime.tryParse(updatedAtRaw) : null,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'pond': pond,
    'status': status,
    'battery': battery,
    'signal': signal,
    'depth': depth,
    'waterTemp': waterTemp,
    'harvestedKg': harvestedKg,
    'firmware': firmware,
    if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
  };

  HarvesterMachine copyWith({
    String? name,
    String? pond,
    String? status,
    double? battery,
    String? signal,
    double? depth,
    double? waterTemp,
    double? harvestedKg,
    String? firmware,
    DateTime? updatedAt,
  }) {
    return HarvesterMachine(
      id: id,
      name: name ?? this.name,
      pond: pond ?? this.pond,
      status: status ?? this.status,
      battery: battery ?? this.battery,
      signal: signal ?? this.signal,
      depth: depth ?? this.depth,
      waterTemp: waterTemp ?? this.waterTemp,
      harvestedKg: harvestedKg ?? this.harvestedKg,
      firmware: firmware ?? this.firmware,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
