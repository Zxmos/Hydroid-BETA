import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../shared/widgets/status_badge.dart';
import 'fleet_controller.dart';

class MachineDetailScreen extends ConsumerWidget {
  const MachineDetailScreen({super.key, required this.machineId});

  final String machineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machine = ref.watch(
      fleetProvider.select((s) {
        for (final item in s.machines) {
          if (item.id.toUpperCase() == machineId.toUpperCase()) return item;
        }
        return null;
      }),
    );

    if (machine == null) {
      return Scaffold(
        appBar: AppBar(title: Text(machineId)),
        body: const Center(child: Text('Harvester not found in synced fleet.')),
      );
    }

    final updatedText = machine.updatedAt != null
        ? machine.updatedAt!.toLocal().toString().split('.').first
        : 'Server timestamp unavailable';

    return Scaffold(
      appBar: AppBar(title: Text(machine.name)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${machine.id} • ${machine.pond}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: HydroColors.deepNavy,
                              ),
                            ),
                          ),
                          StatusBadge(
                            label: machine.status,
                            tone: StatusTone.neutral,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Last synced record: $updatedText',
                        style: const TextStyle(
                          fontSize: 12,
                          color: HydroColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Firmware: ${machine.firmware} • Signal: ${machine.signal}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: HydroColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _TelemetryTile(
                    label: 'Battery',
                    value: '${machine.battery.toStringAsFixed(0)}%',
                    icon: Icons.battery_charging_full,
                  ),
                  _TelemetryTile(
                    label: 'Water Temp',
                    value: '${machine.waterTemp.toStringAsFixed(1)} °C',
                    icon: Icons.thermostat_outlined,
                  ),
                  _TelemetryTile(
                    label: 'Operating Depth',
                    value: '${machine.depth.toStringAsFixed(2)} m',
                    icon: Icons.vertical_align_bottom,
                  ),
                  _TelemetryTile(
                    label: 'Harvested',
                    value: '${machine.harvestedKg.toStringAsFixed(1)} kg',
                    icon: Icons.scale_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                color: HydroColors.iceSurface.withValues(alpha: 0.35),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            color: HydroColors.deepNavy,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Hardware Control Guardrail',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: HydroColors.deepNavy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Direct actuator and emergency-stop commands are disabled until a verified physical transport protocol and hardware E-stop are configured. Use Demo Mode to test simulated controls.',
                        style: TextStyle(
                          fontSize: 13,
                          color: HydroColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/demo'),
                        icon: const Icon(Icons.science_outlined),
                        label: const Text('Open Demo Mode Sandbox'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TelemetryTile extends StatelessWidget {
  const _TelemetryTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: HydroColors.slateAccent),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: HydroColors.deepNavy,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: HydroColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
