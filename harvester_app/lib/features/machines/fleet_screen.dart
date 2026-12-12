import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/harvester_machine.dart';
import '../../shared/widgets/error_banner.dart';
import '../../shared/widgets/status_badge.dart';
import 'fleet_controller.dart';

class FleetScreen extends ConsumerWidget {
  const FleetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machines = ref.watch(fleetProvider.select((s) => s.machines));
    final isSyncing = ref.watch(fleetProvider.select((s) => s.isSyncing));
    final errorMessage = ref.watch(fleetProvider.select((s) => s.errorMessage));
    final onlineCount = machines
        .where(
          (machine) => const {
            'online',
            'active',
            'harvesting',
          }.contains(machine.status.toLowerCase()),
        )
        .length;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 18,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'TEST',
              style: TextStyle(
                color: HydroColors.moonBlue,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            Text(
              'My Machines',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Fleet information',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('My Machines'),
                content: const Text(
                  'Machines linked to your operator account appear here. '
                  'Direct Control opens the isolated simulator; physical '
                  'machine commands are not enabled.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
            icon: const Icon(Icons.info_outline),
          ),
          IconButton(
            tooltip: 'Sync now',
            onPressed: isSyncing
                ? null
                : () => ref.read(fleetProvider.notifier).syncNow(),
            icon: isSyncing
                ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(fleetProvider.notifier).syncNow(forceRefresh: true),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 116),
              children: [
                if (errorMessage != null) ...[
                  ErrorBanner(
                    message: errorMessage,
                    onRetry: () => ref
                        .read(fleetProvider.notifier)
                        .syncNow(forceRefresh: true),
                  ),
                  const SizedBox(height: 12),
                ],
                _FleetSummary(
                  onlineCount: onlineCount,
                  linkedCount: machines.length,
                  onAdd: () => context.push('/scan'),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'REGISTERED HARVESTER FLEET',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.42,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/demo'),
                      child: const Text(
                        'Direct Control',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                if (machines.isEmpty)
                  _EmptyFleet(
                    onPair: () => context.push('/scan'),
                    onDemo: () => context.go('/demo'),
                  )
                else
                  for (final machine in machines) ...[
                    _MachineCard(key: ValueKey(machine.id), machine: machine),
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 2),
                OutlinedButton.icon(
                  onPressed: () => context.push('/scan'),
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan QR Code to Add New Machine'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FleetSummary extends StatelessWidget {
  const _FleetSummary({
    required this.onlineCount,
    required this.linkedCount,
    required this.onAdd,
  });

  final int onlineCount;
  final int linkedCount;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.circle, size: 10, color: colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$onlineCount Online / $linkedCount Linked',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tap any harvester below to view its telemetry and status',
                    style: TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(70, 42),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyFleet extends StatelessWidget {
  const _EmptyFleet({required this.onPair, required this.onDemo});

  final VoidCallback onPair;
  final VoidCallback onDemo;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Icon(
              Icons.directions_boat_outlined,
              size: 36,
              color: Theme.of(context).brightness == Brightness.dark
                  ? HydroColors.moonBlue
                  : HydroColors.midnightNavy,
            ),
            const SizedBox(height: 8),
            const Text(
              'No Paired Harvesters Yet',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Add a harvester by scanning its QR code or try the local simulator.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(onPressed: onPair, child: const Text('Scan QR')),
                OutlinedButton(onPressed: onDemo, child: const Text('Demo')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MachineCard extends StatelessWidget {
  const _MachineCard({super.key, required this.machine});

  final HarvesterMachine machine;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final machineAccent = isDark
        ? HydroColors.moonBlue
        : HydroColors.midnightNavy;
    final machineAccentSurface = isDark
        ? HydroColors.steelBlue.withValues(alpha: 0.18)
        : HydroColors.moonBlue;
    final tone = switch (machine.status.toLowerCase()) {
      'online' || 'active' || 'harvesting' => StatusTone.success,
      'standby' || 'idle' => StatusTone.neutral,
      'warning' || 'low battery' => StatusTone.warning,
      _ => StatusTone.error,
    };
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () =>
            context.push('/fleet/machine/${Uri.encodeComponent(machine.id)}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: machineAccentSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark
                        ? HydroColors.steelBlue.withValues(alpha: 0.6)
                        : HydroColors.steelBlue,
                  ),
                ),
                child: Icon(
                  Icons.directions_boat_filled_outlined,
                  color: machineAccent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          machine.id,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 6),
                        StatusBadge(label: machine.status, tone: tone),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      machine.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      machine.pond,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: colorScheme.onSurface.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: machineAccentSurface,
                ),
                child: Icon(Icons.chevron_right, color: machineAccent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
