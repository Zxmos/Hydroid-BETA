import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/usage_history_entry.dart';
import '../../shared/widgets/error_banner.dart';
import '../machines/fleet_controller.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear Usage History?'),
        content: const Text(
          'This removes all synced usage logs for your operator account from the server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final err = await ref.read(fleetProvider.notifier).clearHistory();
    if (!context.mounted || err == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final history = ref.watch(fleetProvider.select((s) => s.history));
    final errorMessage = ref.watch(fleetProvider.select((s) => s.errorMessage));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Usage History'),
        actions: [
          if (history.isNotEmpty)
            IconButton(
              tooltip: 'Clear history',
              onPressed: () => _confirmClear(context, ref),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(fleetProvider.notifier).syncNow(forceRefresh: true),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: history.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      if (errorMessage != null) ...[
                        ErrorBanner(
                          message: errorMessage,
                          onRetry: () => ref
                              .read(fleetProvider.notifier)
                              .syncNow(forceRefresh: true),
                        ),
                        const SizedBox(height: 16),
                      ],
                      const SizedBox(height: 48),
                      Icon(
                        Icons.history,
                        size: 48,
                        color: colorScheme.secondary,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No Usage History Logged',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Pairing events and operator activity synced to the server will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: history.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _HistoryCard(
                      key: ValueKey(history[index].id),
                      entry: history[index],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({super.key, required this.entry});

  final UsageHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colorScheme.surfaceContainerHighest,
          foregroundColor: colorScheme.onSurface,
          child: const Icon(Icons.event_note_outlined),
        ),
        title: Text(
          '${entry.action} • ${entry.machineName} (${entry.machineId})',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            entry.details.isEmpty
                ? entry.timestamp
                : '${entry.details}\n${entry.timestamp}',
            style: TextStyle(
              color: colorScheme.onSurface.withValues(alpha: 0.75),
            ),
          ),
        ),
        isThreeLine: entry.details.isNotEmpty,
      ),
    );
  }
}
