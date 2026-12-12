import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'theme.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/demo/demo_screen.dart';
import '../features/history/history_screen.dart';
import '../features/machines/fleet_screen.dart';
import '../features/machines/machine_detail_screen.dart';
import '../features/machines/qr_scan_screen.dart';
import '../features/settings/operator_profile_screen.dart';
import '../features/settings/settings_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final listenable = ref.watch(authListenableProvider);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: listenable,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final loc = state.matchedLocation;
      final isAuthRoute = loc == '/login' || loc == '/register';

      return switch (authState) {
        AuthInitializing() => loc == '/splash' ? null : '/splash',
        AuthUnauthenticated() => isAuthRoute ? null : '/login',
        AuthAuthenticated() =>
          (isAuthRoute || loc == '/splash') ? '/fleet' : null,
      };
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const _SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(path: '/scan', builder: (context, state) => const QrScanScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            _AppNavigationShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/fleet',
                builder: (context, state) => const FleetScreen(),
                routes: [
                  GoRoute(
                    path: 'machine/:id',
                    builder: (context, state) => MachineDetailScreen(
                      machineId: state.pathParameters['id'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                builder: (context, state) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/demo',
                builder: (context, state) => const DemoScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const OperatorProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('Restoring HydroReap session...'),
          ],
        ),
      ),
    );
  }
}

class _AppNavigationShell extends ConsumerStatefulWidget {
  const _AppNavigationShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<_AppNavigationShell> createState() =>
      _AppNavigationShellState();
}

class _AppNavigationShellState extends ConsumerState<_AppNavigationShell> {
  bool _menuOpen = false;

  StatefulNavigationShell get navigationShell => widget.navigationShell;

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
    setState(() => _menuOpen = false);
  }

  Future<void> _signOut() async {
    setState(() => _menuOpen = false);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign Out?'),
        content: const Text(
          'Sign out of your operator session on this device?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= 900;
        if (useRail) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: _onSelect,
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.directions_boat_outlined),
                      selectedIcon: Icon(Icons.directions_boat),
                      label: Text('Fleet'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.history_outlined),
                      selectedIcon: Icon(Icons.history),
                      label: Text('History'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.science_outlined),
                      selectedIcon: Icon(Icons.science),
                      label: Text('Demo'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.settings_outlined),
                      selectedIcon: Icon(Icons.settings),
                      label: Text('Settings'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: Text('Profile'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: navigationShell),
              ],
            ),
          );
        }

        return Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              navigationShell,
              if (!_menuOpen)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(
                      height: 86,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Theme.of(
                              context,
                            ).scaffoldBackgroundColor.withValues(alpha: 0.62),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_menuOpen)
                Positioned.fill(
                  child: _OperationsMenu(
                    onClose: () => setState(() => _menuOpen = false),
                    onFleet: () => _onSelect(0),
                    onHistory: () => _onSelect(1),
                    onDemo: () => _onSelect(2),
                    onSettings: () => _onSelect(3),
                    onProfile: () => _onSelect(4),
                    onScan: () {
                      setState(() => _menuOpen = false);
                      context.push('/scan');
                    },
                    onSignOut: _signOut,
                  ),
                ),
              if (!_menuOpen)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 20,
                  child: Center(
                    child: _MenuButton(
                      onTap: () => setState(() => _menuOpen = true),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _OperationsMenu extends StatelessWidget {
  const _OperationsMenu({
    required this.onClose,
    required this.onFleet,
    required this.onHistory,
    required this.onDemo,
    required this.onSettings,
    required this.onProfile,
    required this.onScan,
    required this.onSignOut,
  });

  final VoidCallback onClose;
  final VoidCallback onFleet;
  final VoidCallback onHistory;
  final VoidCallback onDemo;
  final VoidCallback onSettings;
  final VoidCallback onProfile;
  final VoidCallback onScan;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HydroColors.midnightNavy,
      child: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 120),
              children: [
                const Text(
                  'Harvester Operations',
                  style: TextStyle(
                    color: HydroColors.primaryText,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Divider(color: HydroColors.steelBlue.withValues(alpha: 0.58)),
                Row(
                  children: [
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.directions_boat_filled_outlined,
                        label: 'My Machines',
                        onTap: onFleet,
                      ),
                    ),
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.qr_code_scanner,
                        label: 'Scan QR',
                        onTap: onScan,
                      ),
                    ),
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.science_outlined,
                        label: 'Direct Control\n(Simulated)',
                        onTap: onDemo,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'System',
                  style: TextStyle(
                    color: HydroColors.primaryText,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Divider(color: HydroColors.steelBlue.withValues(alpha: 0.58)),
                Align(
                  alignment: Alignment.center,
                  child: _MenuAction(
                    icon: Icons.settings,
                    label: 'Settings',
                    onTap: onSettings,
                  ),
                ),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Operator Account',
                        style: TextStyle(
                          color: HydroColors.primaryText,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      'Usage & Profile',
                      style: TextStyle(
                        color: HydroColors.secondaryText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Divider(color: HydroColors.steelBlue.withValues(alpha: 0.58)),
                Row(
                  children: [
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.person,
                        label: 'Profile',
                        onTap: onProfile,
                      ),
                    ),
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.history,
                        label: 'History',
                        onTap: onHistory,
                      ),
                    ),
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.logout,
                        label: 'Logout',
                        isDestructive: true,
                        onTap: onSignOut,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 22,
              child: Center(child: _MenuButton(onTap: onClose, close: true)),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuAction extends StatelessWidget {
  const _MenuAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = isDestructive ? colorScheme.error : HydroColors.primaryText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(color: color.withValues(alpha: 0.7)),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: HydroColors.primaryText,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.onTap, this.close = false});

  final VoidCallback onTap;
  final bool close;

  @override
  Widget build(BuildContext context) {
    final accentColor = close
        ? HydroColors.primaryText
        : Theme.of(context).brightness == Brightness.dark
        ? HydroColors.secondaryText
        : HydroColors.midnightNavy;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: accentColor, width: 2),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.24),
                blurRadius: 10,
              ),
            ],
          ),
          child: Container(
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: accentColor.withValues(alpha: 0.72),
                width: 1.4,
              ),
            ),
            child: Center(
              child: Text(
                close ? 'Tap to\nclose' : 'Menu',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: accentColor,
                  fontSize: close ? 13 : 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
