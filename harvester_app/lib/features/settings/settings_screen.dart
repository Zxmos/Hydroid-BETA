import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/theme_mode_controller.dart';
import '../../core/api/api_config.dart';
import '../../core/providers.dart';
import '../machines/fleet_controller.dart';
import '../auth/auth_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _editEndpoint(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: ref.read(baseUrlProvider));
    String? error;
    final next = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Server Endpoint'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: 'Backend URL',
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!ApiConfig.isValidHttpUrl(controller.text)) {
                  setDialogState(() {
                    error = 'Enter a valid http:// or https:// URL';
                  });
                  return;
                }
                Navigator.of(dialogContext).pop(controller.text);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (next != null) {
      await ref.read(baseUrlProvider.notifier).setBaseUrl(next);
    }
  }

  Future<void> _setDarkMode(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    try {
      await ref
          .read(themeModeProvider.notifier)
          .setThemeMode(enabled ? ThemeMode.dark : ThemeMode.light);
    } on Exception catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save appearance setting: $error')),
      );
    }
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign Out?'),
        content: const Text('Are you sure you want to sign out?'),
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
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final syncBadgeColor = isDark
        ? HydroColors.moonBlue
        : HydroColors.midnightNavy;
    final syncBadgeBackground = isDark
        ? HydroColors.steelBlue.withValues(alpha: 0.38)
        : HydroColors.moonBlue;
    final logoutColor = isDark ? colorScheme.error : HydroColors.errorStrong;
    final auth = ref.watch(authProvider);
    final baseUrl = ref.watch(baseUrlProvider);
    final fleet = ref.watch(fleetProvider);
    final themeMode = ref.watch(themeModeProvider).requireValue;
    final user = auth is AuthAuthenticated ? auth.user : null;
    final selectedMachine = fleet.machines.isEmpty
        ? null
        : fleet.machines.first;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Machine & App Settings',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Text(
              'HydroReap operator preferences',
              style: TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 116),
            children: [
              if (selectedMachine != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Linked to ${selectedMachine.id} (${selectedMachine.name})',
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 11,
                    ),
                  ),
                ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Cloud Database Sync URL',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: syncBadgeBackground,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: syncBadgeColor.withValues(alpha: 0.18),
                              ),
                            ),
                            child: Text(
                              fleet.isSyncing
                                  ? 'SYNCING'
                                  : fleet.lastSyncedAt == null
                                  ? 'API READY'
                                  : 'SYNCED',
                              style: TextStyle(
                                color: syncBadgeColor,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Configure the server endpoint and sync your operator data.',
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => _editEndpoint(context, ref),
                              borderRadius: BorderRadius.circular(14),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  isDense: true,
                                  suffixIcon: Icon(Icons.edit_outlined),
                                ),
                                child: Text(
                                  baseUrl,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: fleet.isSyncing
                                ? null
                                : () => ref
                                      .read(fleetProvider.notifier)
                                      .syncNow(forceRefresh: true),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(72, 46),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            child: const Text('Sync'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (selectedMachine != null) ...[
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Selected Machine Label',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                selectedMachine.name,
                                style: TextStyle(
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.75,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go(
                            '/fleet/machine/${Uri.encodeComponent(selectedMachine.id)}',
                          ),
                          child: const Text('View'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Card(
                child: SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text(
                    'Dark mode',
                    style: TextStyle(fontSize: 14),
                  ),
                  subtitle: Text(
                    'Midnight Navy • Steel Blue • Moon Blue',
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 11,
                    ),
                  ),
                  value: themeMode == ThemeMode.dark,
                  onChanged: (enabled) => _setDarkMode(context, ref, enabled),
                ),
              ),
              if (user != null) ...[
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colorScheme.secondary,
                      foregroundColor: colorScheme.onSecondary,
                      child: const Icon(Icons.person),
                    ),
                    title: Text(
                      user.name.isNotEmpty
                          ? user.name
                          : 'Authenticated Operator',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${user.email} • ${user.operatorId}'),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: logoutColor,
                  side: BorderSide(color: logoutColor.withValues(alpha: 0.85)),
                ),
                onPressed: () => _confirmSignOut(context, ref),
                icon: const Icon(Icons.logout),
                label: const Text('Log Out of Operator Session'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
