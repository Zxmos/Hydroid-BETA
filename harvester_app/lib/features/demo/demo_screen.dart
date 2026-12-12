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
    final state = ref.watch(demoProvider);
    final controller = ref.read(demoProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 62,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'FH-DEMO • Fish Harvester',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            Text(
              'SIMULATED CONTROLS ONLY',
              style: TextStyle(fontSize: 9, letterSpacing: 0.65),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: StatusBadge(label: 'SIMULATED', tone: StatusTone.demo),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 116),
            children: [
              _SafetyNotice(
                isRunning: state.isRunning,
                conveyorActive: state.conveyorActive,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _TelemetryTile(
                      label: 'Harvest Load',
                      value:
                          '${state.simulatedHarvestKg.toStringAsFixed(1)} kg',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TelemetryTile(
                      label: 'Pond Depth',
                      value: '${state.simulatedDepthM.toStringAsFixed(2)} m',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TelemetryTile(
                      label: 'Sim Throttle',
                      value: '${state.targetSpeedPct}%',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _ControlPanel(
                title: 'MACHINE MOVEMENT',
                trailing: state.movement.name.toUpperCase(),
                child: Column(
                  children: [
                    _MovementButton(
                      label: 'FWD',
                      icon: Icons.keyboard_arrow_up,
                      active: state.movement == DemoMovement.forward,
                      onTap: () => controller.setMovement(
                        state.movement == DemoMovement.forward
                            ? DemoMovement.idle
                            : DemoMovement.forward,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _MovementButton(
                          label: 'LEFT',
                          icon: Icons.keyboard_arrow_left,
                          active: state.movement == DemoMovement.left,
                          onTap: () => controller.setMovement(
                            state.movement == DemoMovement.left
                                ? DemoMovement.idle
                                : DemoMovement.left,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _MovementButton(
                          label: 'HOLD',
                          icon: Icons.pause,
                          active: state.movement == DemoMovement.hold,
                          onTap: () =>
                              controller.setMovement(DemoMovement.hold),
                        ),
                        const SizedBox(width: 6),
                        _MovementButton(
                          label: 'RIGHT',
                          icon: Icons.keyboard_arrow_right,
                          active: state.movement == DemoMovement.right,
                          onTap: () => controller.setMovement(
                            state.movement == DemoMovement.right
                                ? DemoMovement.idle
                                : DemoMovement.right,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _MovementButton(
                      label: 'REV',
                      icon: Icons.keyboard_arrow_down,
                      active: state.movement == DemoMovement.reverse,
                      onTap: () => controller.setMovement(
                        state.movement == DemoMovement.reverse
                            ? DemoMovement.idle
                            : DemoMovement.reverse,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SliderCaption(
                      label: 'Thruster Throttle',
                      value: '${state.targetSpeedPct}%',
                    ),
                    Slider(
                      value: state.targetSpeedPct.toDouble(),
                      max: 100,
                      divisions: 20,
                      onChanged: (value) =>
                          controller.setTargetSpeed(value.round()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _ControlPanel(
                title: 'TILT CONTROL',
                trailing: 'LEVEL (${state.tiltDegrees.toStringAsFixed(0)}°)',
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _MovementButton(
                            label: 'TILT UP',
                            icon: Icons.keyboard_double_arrow_up,
                            onTap: () => controller.setTiltDegrees(
                              state.tiltDegrees + 5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _MovementButton(
                            label: 'LEVEL (0°)',
                            icon: Icons.horizontal_rule,
                            active: state.tiltDegrees == 0,
                            onTap: () => controller.setTiltDegrees(0),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _MovementButton(
                            label: 'TILT DOWN',
                            icon: Icons.keyboard_double_arrow_down,
                            onTap: () => controller.setTiltDegrees(
                              state.tiltDegrees - 5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _SliderCaption(
                      label: 'Harvester Tilt Angle',
                      value: '${state.tiltDegrees.toStringAsFixed(0)}°',
                    ),
                    Slider(
                      value: state.tiltDegrees,
                      min: -45,
                      max: 45,
                      divisions: 18,
                      onChanged: controller.setTiltDegrees,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFD52F50),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: controller.simulatedEmergencyStop,
                icon: const Icon(Icons.warning_amber_rounded),
                label: const Text(
                  'SIMULATED EMERGENCY STOP',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(height: 10),
              _ControlPanel(
                title: 'RECENT DEMO ACTIVITY',
                trailing: '${state.logLines.length} logs',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final line in state.logLines.take(3))
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          line,
                          style: const TextStyle(fontSize: 11, height: 1.35),
                        ),
                      ),
                    const Divider(height: 18),
                    FilledButton.tonalIcon(
                      onPressed: controller.toggleSimulation,
                      icon: Icon(
                        state.isRunning ? Icons.pause : Icons.play_arrow,
                      ),
                      label: Text(
                        state.isRunning
                            ? 'Pause Demo Stream'
                            : 'Start Demo Stream',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Simulated Conveyor',
                        style: TextStyle(fontSize: 13),
                      ),
                      subtitle: const Text(
                        'Local preview only',
                        style: TextStyle(fontSize: 11),
                      ),
                      value: state.conveyorActive,
                      onChanged: (_) => controller.toggleConveyor(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SafetyNotice extends StatelessWidget {
  const _SafetyNotice({required this.isRunning, required this.conveyorActive});

  final bool isRunning;
  final bool conveyorActive;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: colorScheme.secondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.secondary.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.science_outlined, color: colorScheme.secondary, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'SIMULATION ONLY • No hardware connected • '
              'Stream ${isRunning ? 'running' : 'paused'} • '
              'Conveyor ${conveyorActive ? 'on' : 'off'}',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
          ),
        ],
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
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 7),
        child: Column(
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colorScheme.onSurface.withValues(alpha: 0.72),
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colorScheme.secondary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ControlPanel extends StatelessWidget {
  const _ControlPanel({
    required this.title,
    required this.trailing,
    required this.child,
  });

  final String title;
  final String trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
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
                      letterSpacing: 0.35,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    trailing,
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

class _MovementButton extends StatelessWidget {
  const _MovementButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 70,
      height: 48,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
          backgroundColor: active
              ? colorScheme.secondary
              : HydroColors.midnightNavy.withValues(alpha: 0.4),
          foregroundColor: active
              ? colorScheme.onSecondary
              : colorScheme.onSurface,
          side: BorderSide(
            color: active
                ? colorScheme.secondary
                : colorScheme.secondary.withValues(alpha: 0.24),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17),
            Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w900),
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
        Expanded(child: Text(label, style: const TextStyle(fontSize: 11))),
        Text(
          value,
          style: TextStyle(
            color: colorScheme.secondary,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
