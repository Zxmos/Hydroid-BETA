import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harvester_app/core/auth/token_storage.dart';
import 'package:harvester_app/core/providers.dart';
import 'package:harvester_app/features/auth/auth_controller.dart';
import 'package:harvester_app/features/demo/demo_controller.dart';
import 'package:harvester_app/features/machines/fleet_controller.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final class _FakeStorage implements SessionStorage {
  _FakeStorage({this.token});

  String? token;
  String? baseUrl;

  @override
  Future<void> deleteToken() async => token = null;

  @override
  Future<String?> readBaseUrl() async => baseUrl;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeBaseUrl(String url) async => baseUrl = url;

  @override
  Future<void> writeToken(String value) async => token = value;
}

void main() {
  group('AuthController', () {
    test(
      'clears stored token and sets message on 401 restoreSession',
      () async {
        final storage = _FakeStorage(token: 'expired-jwt');
        final client = MockClient((_) async {
          return http.Response(
            jsonEncode(<String, Object?>{'ok': false, 'error': 'Expired'}),
            401,
          );
        });

        final container = ProviderContainer(
          overrides: [
            sessionStorageProvider.overrideWithValue(storage),
            httpClientProvider.overrideWithValue(client),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authProvider.notifier).restoreSession();

        final authState = container.read(authProvider);
        expect(authState, isA<AuthUnauthenticated>());
        expect(storage.token, isNull);
        expect(
          (authState as AuthUnauthenticated).errorMessage,
          contains('Session expired'),
        );
      },
    );

    test('login stores token and logout clears session', () async {
      final storage = _FakeStorage();
      final client = MockClient((request) async {
        if (request.url.path == '/api/login') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'ok': true,
              'token': 'fresh-jwt',
              'user': <String, Object?>{
                'id': 1,
                'email': 'op@hydroreap.test',
                'operatorId': 'OP-1234',
                'name': 'Operator',
                'farm': 'North Pond',
              },
              'machines': <Object?>[],
              'history': <Object?>[],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final container = ProviderContainer(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage),
          httpClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(container.dispose);

      final err = await container
          .read(authProvider.notifier)
          .login(emailOrId: 'op@hydroreap.test', password: 'Password123!');
      expect(err, isNull);
      expect(storage.token, 'fresh-jwt');
      expect(container.read(authProvider), isA<AuthAuthenticated>());

      await container.read(authProvider.notifier).logout();
      expect(storage.token, isNull);
      expect(container.read(authProvider), isA<AuthUnauthenticated>());
    });
  });

  group('FleetController', () {
    test('pairMachine upserts machine, logs history, and syncs', () async {
      final storage = _FakeStorage(token: 'valid-jwt');
      final pathsCalled = <String>[];
      var paired = false;

      final client = MockClient((request) async {
        pathsCalled.add('${request.method} ${request.url.path}');
        if (request.url.path == '/api/sync') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'ok': true,
              'machines': paired
                  ? <Object?>[
                      <String, Object?>{
                        'id': 'FH-004',
                        'name': 'Harvester FH-004',
                      },
                    ]
                  : <Object?>[],
              'history': paired
                  ? <Object?>[
                      <String, Object?>{
                        'id': 1,
                        'machineId': 'FH-004',
                        'machineName': 'Harvester FH-004',
                        'action': 'QR Paired',
                      },
                    ]
                  : <Object?>[],
            }),
            200,
          );
        }
        if (request.url.path == '/api/machines') {
          paired = true;
          return http.Response(
            jsonEncode(<String, Object?>{
              'ok': true,
              'machine': <String, Object?>{
                'id': 'FH-004',
                'name': 'Harvester FH-004',
                'pond': 'Sector A',
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/history' && request.method == 'POST') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'ok': true,
              'entry': <String, Object?>{'id': 1, 'action': 'QR Paired'},
            }),
            201,
          );
        }
        return http.Response('{}', 404);
      });

      final container = ProviderContainer(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage),
          httpClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authProvider.notifier).restoreSession();
      final err = await container
          .read(fleetProvider.notifier)
          .pairMachine(machineId: 'fh-004', pond: 'Sector A');

      expect(err, isNull);
      expect(pathsCalled, contains('POST /api/machines'));
      expect(pathsCalled, contains('POST /api/history'));
      expect(container.read(fleetProvider).machines.single.id, 'FH-004');
      expect(container.read(fleetProvider).history.single.action, 'QR Paired');
    });
  });

  group('DemoController', () {
    test('simulated E-Stop stops simulation, conveyor, and resets speed', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final demo = container.read(demoProvider.notifier);
      demo.toggleSimulation();
      demo.toggleConveyor();
      demo.setTargetSpeed(85);
      demo.setMovement(DemoMovement.forward);
      demo.setTiltDegrees(60);

      expect(container.read(demoProvider).isRunning, isTrue);
      expect(container.read(demoProvider).conveyorActive, isTrue);
      expect(container.read(demoProvider).targetSpeedPct, 85);
      expect(container.read(demoProvider).movement, DemoMovement.forward);
      expect(container.read(demoProvider).tiltDegrees, 45);

      demo.simulatedEmergencyStop();

      final stopped = container.read(demoProvider);
      expect(stopped.isRunning, isFalse);
      expect(stopped.conveyorActive, isFalse);
      expect(stopped.movement, DemoMovement.idle);
      expect(stopped.targetSpeedPct, 0);
      expect(stopped.tiltDegrees, 0);
      expect(stopped.logLines.first, contains('SIMULATED E-STOP'));
    });
  });
}
