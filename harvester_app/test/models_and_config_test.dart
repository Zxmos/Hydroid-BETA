import 'package:flutter_test/flutter_test.dart';
import 'package:harvester_app/core/api/api_config.dart';
import 'package:harvester_app/core/models/harvester_machine.dart';
import 'package:harvester_app/core/models/operator_user.dart';
import 'package:harvester_app/core/models/usage_history_entry.dart';

void main() {
  group('ApiConfig', () {
    test('normalizes trailing slashes and validates http/https URLs', () {
      expect(
        ApiConfig.normalizeBaseUrl(' https://hydroreap.onrender.com/ '),
        'https://hydroreap.onrender.com',
      );
      expect(
        ApiConfig.isValidHttpUrl('https://hydroreap.onrender.com'),
        isTrue,
      );
      expect(ApiConfig.isValidHttpUrl('http://10.0.2.2:3000'), isTrue);
      expect(ApiConfig.isValidHttpUrl('ftp://hydroreap.test'), isFalse);
      expect(ApiConfig.isValidHttpUrl('not a url'), isFalse);
    });
  });

  group('Domain models', () {
    test('OperatorUser serializes and deserializes with username fallback', () {
      final user = OperatorUser.fromJson(<String, Object?>{
        'id': 7,
        'username': 'op7@hydroreap.test',
        'operator_id': 'OP-7007',
        'name': 'Alex',
        'farm': 'Laguna North',
        'totalHarvestedKg': 99.5,
      });

      expect(user.email, 'op7@hydroreap.test');
      expect(user.operatorId, 'OP-7007');
      expect(user.role, 'Lead Harvest Operator');
      expect(user.toJson()['totalHarvestedKg'], 99.5);
    });

    test('HarvesterMachine clamps battery and supports copyWith', () {
      final machine = HarvesterMachine.fromJson(<String, Object?>{
        'id': 'FH-004',
        'battery': 142,
        'waterTemp': 28.1,
        'harvestedKg': 15.2,
        'updatedAt': '2026-12-08T10:00:00.000Z',
      });

      expect(machine.battery, 100.0);
      expect(machine.name, 'FH-004');
      expect(machine.updatedAt, isNotNull);

      final updated = machine.copyWith(status: 'Online', battery: 75);
      expect(updated.id, 'FH-004');
      expect(updated.status, 'Online');
      expect(updated.battery, 75);
    });

    test('UsageHistoryEntry handles snake_case and camelCase keys', () {
      final entry = UsageHistoryEntry.fromJson(<String, Object?>{
        'id': 12,
        'machine_id': 'FH-006',
        'machine_name': 'Skimmer Six',
        'action': 'QR Paired',
        'details': 'Paired in Sector 2',
        'timestamp': 'Dec 08, 2026',
      });

      expect(entry.id, 12);
      expect(entry.machineId, 'FH-006');
      expect(entry.machineName, 'Skimmer Six');
    });
  });
}
