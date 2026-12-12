import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harvester_app/app/app.dart';
import 'package:harvester_app/app/theme.dart';
import 'package:harvester_app/core/auth/token_storage.dart';
import 'package:harvester_app/core/providers.dart';
import 'package:harvester_app/shared/widgets/status_badge.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  testWidgets('light error badges use a high-contrast foreground', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildHydroReapTheme(),
        home: const Scaffold(
          body: StatusBadge(label: 'OFFLINE', tone: StatusTone.error),
        ),
      ),
    );

    expect(
      tester.widget<Text>(find.text('OFFLINE')).style?.color,
      HydroColors.errorStrong,
    );
  });

  testWidgets('unauthenticated user lands on LoginScreen', (tester) async {
    SharedPreferences.setMockInitialValues({});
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
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    expect(app.darkTheme!.scaffoldBackgroundColor, const Color(0xFF29344D));
    expect(app.theme!.colorScheme.onSurface, HydroColors.midnightNavy);
    expect(app.darkTheme!.colorScheme.onSurface, HydroColors.primaryText);
    expect(app.theme!.textTheme.bodyMedium?.color, HydroColors.midnightNavy);
    expect(app.darkTheme!.textTheme.bodyMedium?.color, HydroColors.primaryText);
    final lightButtonStyle = app.theme!.filledButtonTheme.style!;
    expect(
      lightButtonStyle.backgroundColor!.resolve({}),
      HydroColors.midnightNavy,
    );
    expect(lightButtonStyle.foregroundColor!.resolve({}), HydroColors.moonBlue);
  });

  testWidgets('authenticated user sees synced fleet and isolated Demo Mode', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'appearance_mode': 'light'});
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
    expect(find.text('1 Online / 1 Linked'), findsOneWidget);

    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('Settings')).dx,
      closeTo(
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
        1,
      ),
    );
    expect(
      tester.widget<Text>(find.text('Harvester Operations')).style?.color,
      HydroColors.primaryText,
    );
    expect(
      tester.widget<Text>(find.text('Usage & Profile')).style?.color,
      HydroColors.secondaryText,
    );
    expect(
      tester.widget<Text>(find.text('Tap to\nclose')).style?.color,
      HydroColors.primaryText,
    );
    expect(
      tester.widget<Text>(find.text('Profile')).style?.color,
      HydroColors.primaryText,
    );
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('Tap to\nclose')).style?.color,
      HydroColors.primaryText,
    );
    expect(
      tester.widget<Text>(find.text('Profile')).style?.color,
      HydroColors.primaryText,
    );
    await tester.tap(find.text('Direct Control\n(Simulated)'));
    await tester.pumpAndSettle();

    expect(find.text('FH-DEMO • Fish Harvester'), findsOneWidget);
    expect(find.text('SIMULATED'), findsOneWidget);
    expect(find.textContaining('No hardware connected'), findsOneWidget);

    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Operator Profile'), findsOneWidget);
    expect(find.text('Lifetime Harvest'), findsOneWidget);
  });
}
