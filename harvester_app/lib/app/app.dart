import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';

class HydroReapApp extends ConsumerWidget {
  const HydroReapApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'HydroReap',
      debugShowCheckedModeBanner: false,
      theme: buildHydroReapTheme(),
      routerConfig: router,
    );
  }
}
