import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/api/api_config.dart';
import '../../core/providers.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final baseUrl = ref.watch(baseUrlProvider);
    final user = auth is AuthAuthenticated ? auth.user : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Operator Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: HydroColors.deepNavy,
                    foregroundColor: Colors.white,
                    child: Icon(Icons.person),
                  ),
                  title: Text(
                    user?.name.isNotEmpty == true
                        ? user!.name
                        : 'Authenticated Operator',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    user == null
                        ? 'Session active via secure JWT storage'
                        : '${user.email} • ${user.operatorId}\n${user.farm} (${user.role})',
                  ),
                  isThreeLine: user != null,
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.dns_outlined),
                  title: const Text('Cloud Sync Server URL'),
                  subtitle: Text(baseUrl),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _editEndpoint(context, ref),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: HydroColors.error,
                ),
                onPressed: () => ref.read(authProvider.notifier).logout(),
                icon: const Icon(Icons.logout),
                label: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
