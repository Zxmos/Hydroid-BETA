import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvester_app/core/api/api_client.dart';
import 'package:harvester_app/core/api/api_result.dart';
import 'package:harvester_app/core/models/harvester_machine.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('HydroReapApiClient', () {
    test('login parses token, user, machines, and history', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/login');
        return http.Response(
          jsonEncode({
            'ok': true,
            'token': 'jwt-abc',
            'user': {
              'id': 1,
              'email': 'op@hydroreap.test',
              'operatorId': 'OP-1001',
              'name': 'Jane Operator',
              'farm': 'Laguna',
              'role': 'Lead Harvest Operator',
              'totalHarvestedKg': 42.5,
            },
            'machines': [
              {
                'id': 'FH-004',
                'name': 'Unit 4',
                'battery': 95,
                'status': 'Online',
              },
            ],
            'history': <Object?>[],
          }),
          200,
        );
      });

      final api = HydroReapApiClient(
        client: client,
        baseUrl: 'https://api.hydroreap.test',
      );
      final result = await api.login(
        emailOrId: 'op@hydroreap.test',
        password: 'Password123!',
      );

      expect(result, isA<ApiSuccess<AuthPayload>>());
      final payload = (result as ApiSuccess<AuthPayload>).data;
      expect(payload.token, 'jwt-abc');
      expect(payload.user.operatorId, 'OP-1001');
      expect(payload.machines.single.id, 'FH-004');
    });

    test('sync handles 304 Not Modified and 401 unauthorized', () async {
      var callCount = 0;
      final client = MockClient((request) async {
        callCount++;
        if (callCount == 1) {
          expect(request.headers['If-None-Match'], '"etag-1"');
          return http.Response('', 304, headers: {'etag': '"etag-1"'});
        }
        return http.Response(
          jsonEncode({
            'ok': false,
            'error': 'A valid bearer token is required',
          }),
          401,
        );
      });

      final api = HydroReapApiClient(
        client: client,
        baseUrl: 'https://api.hydroreap.test',
      );

      final notModified = await api.sync(token: 'jwt', ifNoneMatch: '"etag-1"');
      expect(notModified, isA<ApiSuccess<SyncPayload>>());
      expect((notModified as ApiSuccess<SyncPayload>).data.notModified, isTrue);

      final unauthorized = await api.sync(token: 'expired');
      expect(unauthorized, isA<ApiFailure<SyncPayload>>());
      expect((unauthorized as ApiFailure<SyncPayload>).isUnauthorized, isTrue);
    });

    test('upsertMachine sends machine payload and parses response', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/machines');
        final sent = jsonDecode(request.body) as Map<String, Object?>;
        expect(sent['id'], 'FH-005');
        return http.Response(
          jsonEncode({
            'ok': true,
            'machine': {
              'id': 'FH-005',
              'name': 'Harvester FH-005',
              'pond': 'Sector A',
              'status': 'Standby',
              'battery': 98,
              'signal': 'Strong',
              'depth': 1.5,
              'waterTemp': 27.0,
              'harvestedKg': 0,
              'firmware': 'v4.2.1',
            },
          }),
          200,
        );
      });

      final api = HydroReapApiClient(
        client: client,
        baseUrl: 'https://api.hydroreap.test',
      );
      final result = await api.upsertMachine(
        token: 'jwt',
        machine: const HarvesterMachine(
          id: 'FH-005',
          name: 'Harvester FH-005',
          pond: 'Sector A',
          status: 'Standby',
          battery: 98,
          signal: 'Strong',
          depth: 1.5,
          waterTemp: 27.0,
          harvestedKg: 0,
          firmware: 'v4.2.1',
        ),
      );

      expect(result, isA<ApiSuccess<HarvesterMachine>>());
      expect((result as ApiSuccess<HarvesterMachine>).data.id, 'FH-005');
    });
  });
}
