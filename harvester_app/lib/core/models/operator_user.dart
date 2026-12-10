/// Authenticated HydroReap operator profile.
final class OperatorUser {
  const OperatorUser({
    required this.id,
    required this.email,
    required this.operatorId,
    required this.name,
    required this.farm,
    required this.role,
    required this.totalHarvestedKg,
  });

  final int id;
  final String email;
  final String operatorId;
  final String name;
  final String farm;
  final String role;
  final double totalHarvestedKg;

  factory OperatorUser.fromJson(Map<String, Object?> json) {
    return OperatorUser(
      id: (json['id'] as num?)?.toInt() ?? 0,
      email: (json['email'] ?? json['username'] ?? '') as String,
      operatorId: (json['operatorId'] ?? json['operator_id'] ?? '') as String,
      name: (json['name'] ?? '') as String,
      farm: (json['farm'] ?? '') as String,
      role: (json['role'] ?? 'Lead Harvest Operator') as String,
      totalHarvestedKg: (json['totalHarvestedKg'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'email': email,
    'operatorId': operatorId,
    'name': name,
    'farm': farm,
    'role': role,
    'totalHarvestedKg': totalHarvestedKg,
  };
}
