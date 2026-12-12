import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Isolated Demo Mode state. Never sends actuator commands to physical hardware
/// or mutates real server-backed machine state.
final class DemoState {
  const DemoState({
    this.isRunning = false,
    this.conveyorActive = false,
    this.movement = DemoMovement.idle,
    this.targetSpeedPct = 45,
    this.tiltDegrees = 0,
    this.simulatedBattery = 92.0,
    this.simulatedDepthM = 1.6,
    this.simulatedTempC = 27.4,
    this.simulatedHarvestKg = 14.2,
    this.logLines = const [
      'Demo sandbox ready. Physical hardware is NOT connected.',
    ],
  });

  final bool isRunning;
  final bool conveyorActive;
  final DemoMovement movement;
  final int targetSpeedPct;
  final double tiltDegrees;
  final double simulatedBattery;
  final double simulatedDepthM;
  final double simulatedTempC;
  final double simulatedHarvestKg;
  final List<String> logLines;

  DemoState copyWith({
    bool? isRunning,
    bool? conveyorActive,
    DemoMovement? movement,
    int? targetSpeedPct,
    double? tiltDegrees,
    double? simulatedBattery,
    double? simulatedDepthM,
    double? simulatedTempC,
    double? simulatedHarvestKg,
    List<String>? logLines,
  }) {
    return DemoState(
      isRunning: isRunning ?? this.isRunning,
      conveyorActive: conveyorActive ?? this.conveyorActive,
      movement: movement ?? this.movement,
      targetSpeedPct: targetSpeedPct ?? this.targetSpeedPct,
      tiltDegrees: tiltDegrees ?? this.tiltDegrees,
      simulatedBattery: simulatedBattery ?? this.simulatedBattery,
      simulatedDepthM: simulatedDepthM ?? this.simulatedDepthM,
      simulatedTempC: simulatedTempC ?? this.simulatedTempC,
      simulatedHarvestKg: simulatedHarvestKg ?? this.simulatedHarvestKg,
      logLines: logLines ?? this.logLines,
    );
  }
}

enum DemoMovement { idle, forward, reverse, left, right, hold }

final demoProvider = NotifierProvider<DemoController, DemoState>(
  DemoController.new,
);

final class DemoController extends Notifier<DemoState> {
  Timer? _timer;

  @override
  DemoState build() {
    ref.onDispose(() => _timer?.cancel());
    return const DemoState();
  }

  void toggleSimulation() {
    if (state.isRunning) {
      _timer?.cancel();
      _timer = null;
      state = state.copyWith(
        isRunning: false,
        conveyorActive: false,
        logLines: _appendLog('Simulated run paused.'),
      );
      return;
    }

    state = state.copyWith(
      isRunning: true,
      logLines: _appendLog('Simulated telemetry stream started (Demo Mode).'),
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final deltaKg = state.conveyorActive ? 0.18 : 0.04;
      final drain = state.conveyorActive ? 0.12 : 0.03;
      state = state.copyWith(
        simulatedBattery: (state.simulatedBattery - drain).clamp(15.0, 100.0),
        simulatedHarvestKg: double.parse(
          (state.simulatedHarvestKg + deltaKg).toStringAsFixed(2),
        ),
      );
    });
  }

  void toggleConveyor() {
    final next = !state.conveyorActive;
    state = state.copyWith(
      conveyorActive: next,
      logLines: _appendLog(
        next
            ? 'Simulated conveyor enabled (Demo only).'
            : 'Simulated conveyor disabled.',
      ),
    );
  }

  void setTargetSpeed(int pct) {
    state = state.copyWith(targetSpeedPct: pct.clamp(0, 100));
  }

  void setMovement(DemoMovement movement) {
    state = state.copyWith(
      movement: movement,
      logLines: _appendLog('Simulated movement: ${movement.name}.'),
    );
  }

  void setTiltDegrees(double degrees) {
    state = state.copyWith(tiltDegrees: degrees.clamp(-45, 45).toDouble());
  }

  void simulatedEmergencyStop() {
    _timer?.cancel();
    _timer = null;
    state = state.copyWith(
      isRunning: false,
      conveyorActive: false,
      movement: DemoMovement.idle,
      targetSpeedPct: 0,
      tiltDegrees: 0,
      logLines: _appendLog(
        'SIMULATED E-STOP triggered. Note: physical hardware requires a wired E-stop.',
      ),
    );
  }

  List<String> _appendLog(String line) {
    return [line, ...state.logLines].take(12).toList(growable: false);
  }
}
