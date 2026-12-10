import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harvester_app/app/app.dart';
import 'package:harvester_app/core/auth/token_storage.dart';
import 'package:harvester_app/core/providers.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final class InMemorySessionStorage implements SessionStorage {
  InMemorySessionStorage({this.token, this.baseUrl});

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
  testWidgets('unauthenticated user lands on LoginScreen', (tester) async {
    final storage = InMemorySessionStorage();
    final mockHttp = MockClient((_) async => http.Response('{}', 404));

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

    expect(find.text('HydroReap'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create Operator Account'), findsOneWidget);
  });

  testWidgets('authenticated user sees synced fleet and isolated Demo Mode', (
    tester,
  ) async {
    final storage = InMemorySessionStorage(token: 'valid-jwt');
    final mockHttp = MockClient((request) async {
      if (request.url.path == '/api/sync') {
        return http.Response(
          jsonEncode({
            'ok': true,
            'machines': [
              {
                'id': 'FH-004',
                'name': 'Harvester Alpha',
                'pond': 'North Pond',
                'status': 'Online',
                'battery': 91,
                'signal': 'Strong',
                'depth': 1.8,
                'waterTemp': 27.3,
                'harvestedKg': 18.4,
                'firmware': 'v4.2.1',
              },
            ],
            'history': <Object?>[],
          }),
          200,
          headers: {'etag': '"sync-1"'},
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

    expect(find.text('Harvester Alpha'), findsOneWidget);
    expect(find.text('1 Paired Harvester'), findsOneWidget);

    await tester.tap(find.text('Demo'));
    await tester.pumpAndSettle();

    expect(find.text('Demo Mode Sandbox'), findsOneWidget);
    expect(find.text('SIMULATED'), findsOneWidget);
    expect(
      find.textContaining('never send commands to physical hardware'),
      findsOneWidget,
    );
  });
}
