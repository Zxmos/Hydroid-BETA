import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../shared/widgets/status_badge.dart';
import 'demo_controller.dart';

/// Isolated Demo Mode sandbox. All readings and controls are simulated locally.
class DemoScreen extends ConsumerWidget {
  const DemoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isRunning = ref.watch(demoProvider.select((s) => s.isRunning));
    final conveyorActive = ref.watch(
      demoProvider.select((s) => s.conveyorActive),
    );
    final speed = ref.watch(demoProvider.select((s) => s.targetSpeedPct));
    final battery = ref.watch(demoProvider.select((s) => s.simulatedBattery));
    final harvest = ref.watch(demoProvider.select((s) => s.simulatedHarvestKg));
    final logs = ref.watch(demoProvider.select((s) => s.logLines));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Demo Mode Sandbox'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: StatusBadge(label: 'SIMULATED', tone: StatusTone.demo),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: HydroColors.demoBadge.withValues(alpha: 0.08),
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.science_outlined,
                        color: HydroColors.demoBadge,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'DEMO MODE ONLY: Telemetry and actuator buttons on this screen are locally simulated and never send commands to physical hardware.',
                          style: TextStyle(
                            color: HydroColors.deepNavy,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              RepaintBoundary(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Simulated Telemetry (FH-DEMO)',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: HydroColors.deepNavy,
                              ),
                            ),
                            StatusBadge(
                              label: isRunning ? 'Streaming' : 'Paused',
                              tone: isRunning
                                  ? StatusTone.demo
                                  : StatusTone.neutral,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _SimMetric(
                              label: 'Sim Battery',
                              value: '${battery.toStringAsFixed(1)}%',
                            ),
                            _SimMetric(
                              label: 'Sim Yield',
                              value: '${harvest.toStringAsFixed(2)} kg',
                            ),
                            _SimMetric(label: 'Sim Speed', value: '$speed%'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.icon(
                        onPressed: () =>
                            ref.read(demoProvider.notifier).toggleSimulation(),
                        icon: Icon(isRunning ? Icons.pause : Icons.play_arrow),
                        label: Text(
                          isRunning ? 'Pause Demo Stream' : 'Start Demo Stream',
                        ),
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Simulated Conveyor'),
                        subtitle: const Text('Local UI preview only'),
                        value: conveyorActive,
                        onChanged: (_) =>
                            ref.read(demoProvider.notifier).toggleConveyor(),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Simulated Throttle: $speed%',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Slider(
                        value: speed.toDouble(),
                        max: 100,
                        divisions: 20,
                        onChanged: (v) => ref
                            .read(demoProvider.notifier)
                            .setTargetSpeed(v.round()),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: HydroColors.error,
                          side: const BorderSide(color: HydroColors.error),
                        ),
                        onPressed: () => ref
                            .read(demoProvider.notifier)
                            .simulatedEmergencyStop(),
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('Simulated E-Stop (Demo Only)'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Simulator Log',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: HydroColors.deepNavy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final line in logs)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '• $line',
                            style: const TextStyle(
                              fontSize: 12,
                              color: HydroColors.textMuted,
                            ),
                          ),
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

class _SimMetric extends StatelessWidget {
  const _SimMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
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
          style: const TextStyle(fontSize: 12, color: HydroColors.textMuted),
        ),
      ],
    );
  }
}
