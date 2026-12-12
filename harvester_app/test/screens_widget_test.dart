import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harvester_app/app/app.dart';
import 'package:harvester_app/core/auth/token_storage.dart';
import 'package:harvester_app/core/providers.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class _MemoryStorage implements SessionStorage {
  _MemoryStorage({this.token});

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
  testWidgets(
    'LoginScreen validates empty fields and signs in into FleetScreen',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = _MemoryStorage();
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/login') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'ok': true,
              'token': 'jwt-123',
              'user': <String, Object?>{
                'id': 1,
                'email': 'alice@hydroreap.test',
                'operatorId': 'OP-4040',
                'name': 'Alice',
                'farm': 'West Sector',
              },
              'machines': <Object?>[],
              'history': <Object?>[],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStorageProvider.overrideWithValue(storage),
            httpClientProvider.overrideWithValue(mockHttp),
          ],
          child: const HydroReapApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Empty submit triggers form validators
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      expect(find.text('Enter your email or operator ID'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);

      // Valid credentials sign in and navigate to FleetScreen
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email or Operator ID'),
        'alice@hydroreap.test',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'Password123!',
      );
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(find.text('My Machines'), findsOneWidget);
      expect(find.text('No Paired Harvesters Yet'), findsOneWidget);

      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Dark mode'), findsOneWidget);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.light);
      expect(
        (await SharedPreferences.getInstance()).getString('appearance_mode'),
        'light',
      );

      await tester.tap(find.text('Log Out of Operator Session'));
      await tester.pumpAndSettle();
      expect(find.text('Sign Out?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Machine & App Settings'), findsOneWidget);

      await tester.tap(find.text('Log Out of Operator Session'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out').last);
      await tester.pumpAndSettle();
      expect(find.text('Sign In'), findsOneWidget);
    },
  );

  testWidgets(
    'MachineDetailScreen shows hardware guardrail and HistoryScreen clears logs',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = _MemoryStorage(token: 'jwt-valid');
      var cleared = false;

      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/sync') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'ok': true,
              'machines': <Object?>[
                <String, Object?>{
                  'id': 'FH-004',
                  'name': 'Harvester Alpha',
                  'pond': 'North Pond',
                  'status': 'Online',
                  'battery': 87,
                  'signal': 'Strong',
                  'depth': 1.75,
                  'waterTemp': 26.8,
                  'harvestedKg': 22.5,
                  'firmware': 'v4.2.1',
                  'updatedAt': '2026-12-08T12:00:00.000Z',
                },
              ],
              'history': cleared
                  ? <Object?>[]
                  : <Object?>[
                      <String, Object?>{
                        'id': 10,
                        'machineId': 'FH-004',
                        'machineName': 'Harvester Alpha',
                        'action': 'QR Paired',
                        'details': 'Paired at North Pond',
                        'timestamp': 'Dec 08, 2026',
                      },
                    ],
            }),
            200,
          );
        }
        if (request.url.path == '/api/history' && request.method == 'DELETE') {
          cleared = true;
          return http.Response(jsonEncode(<String, Object?>{'ok': true}), 200);
        }
        return http.Response('{}', 404);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionStorageProvider.overrideWithValue(storage),
            httpClientProvider.overrideWithValue(mockHttp),
          ],
          child: const HydroReapApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open MachineDetailScreen
      await tester.tap(find.text('Harvester Alpha'));
      await tester.pumpAndSettle();
      expect(find.text('Hardware Control Guardrail'), findsOneWidget);
      expect(find.text('22.5 kg'), findsOneWidget);

      // Back to Fleet, then switch to History tab
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();

      expect(find.text('QR Paired • Harvester Alpha (FH-004)'), findsOneWidget);

      // Clear history via confirmation dialog
      await tester.tap(find.byTooltip('Clear history'));
      await tester.pumpAndSettle();
      expect(find.text('Clear Usage History?'), findsOneWidget);

      await tester.tap(find.text('Clear All'));
      await tester.pumpAndSettle();

      expect(find.text('No Usage History Logged'), findsOneWidget);
    },
  );
}
