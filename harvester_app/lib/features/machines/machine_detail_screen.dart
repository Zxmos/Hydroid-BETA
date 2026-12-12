import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/widgets/status_badge.dart';
import 'fleet_controller.dart';

class MachineDetailScreen extends ConsumerWidget {
  const MachineDetailScreen({super.key, required this.machineId});

  final String machineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final machine = ref.watch(
      fleetProvider.select((state) {
        for (final item in state.machines) {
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
      appBar: AppBar(
        toolbarHeight: 62,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${machine.id} • ${machine.name}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            Text(
              'Telemetry updated $updatedText',
              style: const TextStyle(fontSize: 9),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: StatusBadge(label: machine.status, tone: StatusTone.neutral),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 116),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _TelemetryTile(
                      label: 'Harvest Load',
                      value: '${machine.harvestedKg.toStringAsFixed(1)} kg',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TelemetryTile(
                      label: 'Pond Depth',
                      value: '${machine.depth.toStringAsFixed(2)} m',
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: _TelemetryTile(
                      label: 'Thrusters',
                      value: 'Unavailable',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const _ReadOnlyControls(
                title: 'MACHINE MOVEMENT',
                badge: 'READ ONLY',
                child: Column(
                  children: [
                    _DisabledControlButton(
                      icon: Icons.keyboard_arrow_up,
                      label: 'FWD',
                    ),
                    SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _DisabledControlButton(
                          icon: Icons.keyboard_arrow_left,
                          label: 'LEFT',
                        ),
                        SizedBox(width: 6),
                        _DisabledControlButton(
                          icon: Icons.pause,
                          label: 'HOLD',
                        ),
                        SizedBox(width: 6),
                        _DisabledControlButton(
                          icon: Icons.keyboard_arrow_right,
                          label: 'RIGHT',
                        ),
                      ],
                    ),
                    SizedBox(height: 4),
                    _DisabledControlButton(
                      icon: Icons.keyboard_arrow_down,
                      label: 'REV',
                    ),
                    SizedBox(height: 8),
                    _SliderCaption(
                      label: 'Thruster Throttle',
                      value: 'Unavailable',
                    ),
                    Slider(value: 0, onChanged: null),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const _ReadOnlyControls(
                title: 'TILT CONTROL',
                badge: 'NOT CONNECTED',
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _DisabledControlButton(
                            icon: Icons.keyboard_double_arrow_up,
                            label: 'TILT UP',
                          ),
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: _DisabledControlButton(
                            icon: Icons.horizontal_rule,
                            label: 'LEVEL (0°)',
                          ),
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: _DisabledControlButton(
                            icon: Icons.keyboard_double_arrow_down,
                            label: 'TILT DOWN',
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    _SliderCaption(
                      label: 'Harvester Tilt Angle',
                      value: 'Unavailable',
                    ),
                    Slider(value: 0, onChanged: null),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.shield_outlined, color: colorScheme.secondary),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hardware Control Guardrail',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            SizedBox(height: 5),
                            Text(
                              'This page displays server telemetry only. '
                              'Movement and emergency-stop controls are disabled '
                              'until a verified hardware protocol is available.',
                              style: TextStyle(fontSize: 11, height: 1.35),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => context.go('/demo'),
                icon: const Icon(Icons.science_outlined),
                label: const Text('Open Simulated Controller'),
              ),
              const SizedBox(height: 8),
              Text(
                'Battery ${machine.battery.toStringAsFixed(0)}%  •  '
                'Water ${machine.waterTemp.toStringAsFixed(1)} °C  •  '
                'Signal ${machine.signal}  •  Firmware ${machine.firmware}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurface.withValues(alpha: 0.68),
                  fontSize: 10,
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
  const _TelemetryTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 5),
        child: Column(
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colorScheme.onSurface.withValues(alpha: 0.72),
                fontSize: 9,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colorScheme.secondary,
                fontSize: value.length > 8 ? 12 : 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadOnlyControls extends StatelessWidget {
  const _ReadOnlyControls({
    required this.title,
    required this.badge,
    required this.child,
  });

  final String title;
  final String badge;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondary.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      color: colorScheme.secondary,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _DisabledControlButton extends StatelessWidget {
  const _DisabledControlButton({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 70,
      height: 46,
      child: OutlinedButton(
        onPressed: null,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16),
            Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderCaption extends StatelessWidget {
  const _SliderCaption({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 10))),
        Text(
          value,
          style: TextStyle(
            color: colorScheme.onSurface.withValues(alpha: 0.62),
            fontSize: 9,
          ),
        ),
      ],
    );
  }
}
