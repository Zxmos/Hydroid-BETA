import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';
import 'theme_mode_controller.dart';

class HydroReapApp extends ConsumerWidget {
  const HydroReapApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeState = ref.watch(themeModeProvider);
    return themeState.when(
      data: (themeMode) => MaterialApp.router(
        title: 'HydroReap',
        debugShowCheckedModeBanner: false,
        theme: buildHydroReapTheme(),
        darkTheme: buildHydroReapDarkTheme(),
        themeMode: themeMode,
        routerConfig: router,
      ),
      loading: () => MaterialApp(
        title: 'HydroReap',
        debugShowCheckedModeBanner: false,
        theme: buildHydroReapDarkTheme(),
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      error: (error, _) => MaterialApp(
        title: 'HydroReap',
        debugShowCheckedModeBanner: false,
        theme: buildHydroReapDarkTheme(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Unable to load appearance setting: $error'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => ref.invalidate(themeModeProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
