import 'package:flutter_test/flutter_test.dart';
import 'package:harvester_app/core/models/qr_payload.dart';

void main() {
  group('QrMachinePayload.tryParse', () {
    test('parses plain harvester IDs case-insensitively', () {
      final parsed = QrMachinePayload.tryParse('fh-004');
      expect(parsed, isNotNull);
      expect(parsed!.machineId, 'FH-004');
    });

    test('parses JSON payload with optional name and pond', () {
      final parsed = QrMachinePayload.tryParse(
        '{"id":"fh-010","name":"Delta Skimmer","pond":"Pond East"}',
      );
      expect(parsed, isNotNull);
      expect(parsed!.machineId, 'FH-010');
      expect(parsed.suggestedName, 'Delta Skimmer');
      expect(parsed.suggestedPond, 'Pond East');
    });

    test('parses URL query and path IDs', () {
      final byQuery = QrMachinePayload.tryParse(
        'https://hydroreap.example/pair?id=FH-007',
      );
      expect(byQuery?.machineId, 'FH-007');

      final byPath = QrMachinePayload.tryParse(
        'https://hydroreap.example/qr/FH-008',
      );
      expect(byPath?.machineId, 'FH-008');
    });

    test('extracts embedded FH-xxx token from descriptive label', () {
      final parsed = QrMachinePayload.tryParse(
        'HydroReap Unit FH-012 Sector 3',
      );
      expect(parsed?.machineId, 'FH-012');
    });

    test('returns null on empty or invalid strings', () {
      expect(QrMachinePayload.tryParse(''), isNull);
      expect(QrMachinePayload.tryParse('not a valid id!!'), isNull);
    });
  });
}
