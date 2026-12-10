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
    final lastSyncedAt = ref.watch(fleetProvider.select((s) => s.lastSyncedAt));

    return Scaffold(
      appBar: AppBar(
        title: const Text('HydroReap Fleet'),
        actions: [
          IconButton(
            tooltip: 'Sync now',
            onPressed: isSyncing
                ? null
                : () => ref.read(fleetProvider.notifier).syncNow(),
            icon: isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sync),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/scan'),
        backgroundColor: HydroColors.deepNavy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Pair QR'),
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(fleetProvider.notifier).syncNow(forceRefresh: true),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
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
                    _SyncSummaryCard(
                      machineCount: machines.length,
                      lastSyncedAt: lastSyncedAt,
                    ),
                    const SizedBox(height: 16),
                    if (machines.isEmpty)
                      _EmptyFleetCard(
                        onPairTap: () => context.push('/scan'),
                        onDemoTap: () => context.go('/demo'),
                      )
                    else if (isWide)
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              mainAxisExtent: 158,
                            ),
                        itemCount: machines.length,
                        itemBuilder: (context, index) => _MachineCard(
                          key: ValueKey(machines[index].id),
                          machine: machines[index],
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: machines.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _MachineCard(
                          key: ValueKey(machines[index].id),
                          machine: machines[index],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SyncSummaryCard extends StatelessWidget {
  const _SyncSummaryCard({
    required this.machineCount,
    required this.lastSyncedAt,
  });

  final int machineCount;
  final DateTime? lastSyncedAt;

  @override
  Widget build(BuildContext context) {
    final syncedLabel = lastSyncedAt == null
        ? 'Not synced yet'
        : 'Synced ${lastSyncedAt!.hour.toString().padLeft(2, '0')}:${lastSyncedAt!.minute.toString().padLeft(2, '0')}:${lastSyncedAt!.second.toString().padLeft(2, '0')}';

    return Card(
      color: HydroColors.deepNavy,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(
              Icons.hub_outlined,
              color: HydroColors.iceSurface,
              size: 30,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$machineCount Paired Harvester${machineCount == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    syncedLabel,
                    style: const TextStyle(
                      color: HydroColors.iceSurface,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const StatusBadge(label: 'Cloud Sync', tone: StatusTone.neutral),
          ],
        ),
      ),
    );
  }
}

class _EmptyFleetCard extends StatelessWidget {
  const _EmptyFleetCard({required this.onPairTap, required this.onDemoTap});

  final VoidCallback onPairTap;
  final VoidCallback onDemoTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              Icons.qr_code_2,
              size: 48,
              color: HydroColors.slateAccent,
            ),
            const SizedBox(height: 12),
            const Text(
              'No Paired Harvesters Yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: HydroColors.deepNavy,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Scan a HydroReap machine QR code to pair it to your operator account, or explore the isolated Demo Mode simulator.',
              textAlign: TextAlign.center,
              style: TextStyle(color: HydroColors.textMuted),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: onPairTap,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan QR Code'),
                ),
                OutlinedButton.icon(
                  onPressed: onDemoTap,
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('Open Demo Mode'),
                ),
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
    final tone = switch (machine.status.toLowerCase()) {
      'online' || 'active' || 'harvesting' => StatusTone.success,
      'standby' || 'idle' => StatusTone.neutral,
      'warning' || 'low battery' => StatusTone.warning,
      _ => StatusTone.error,
    };

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () =>
            context.push('/machine/${Uri.encodeComponent(machine.id)}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      machine.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: HydroColors.deepNavy,
                      ),
                    ),
                  ),
                  StatusBadge(label: machine.status, tone: tone),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${machine.id} • ${machine.pond}',
                style: const TextStyle(
                  fontSize: 13,
                  color: HydroColors.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MetricPill(
                    icon: Icons.battery_charging_full,
                    label: '${machine.battery.toStringAsFixed(0)}%',
                  ),
                  _MetricPill(
                    icon: Icons.thermostat_outlined,
                    label: '${machine.waterTemp.toStringAsFixed(1)}°C',
                  ),
                  _MetricPill(
                    icon: Icons.scale_outlined,
                    label: '${machine.harvestedKg.toStringAsFixed(1)} kg',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: HydroColors.slateAccent),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: HydroColors.deepNavy,
          ),
        ),
      ],
    );
  }
}
