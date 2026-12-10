import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_result.dart';
import '../../core/models/harvester_machine.dart';
import '../../core/models/usage_history_entry.dart';
import '../../core/providers.dart';
import '../auth/auth_controller.dart';

/// Unified fleet & history state updated in a single ETag-cached `/api/sync`.
final class FleetState {
  const FleetState({
    this.machines = const [],
    this.history = const [],
    this.isSyncing = false,
    this.errorMessage,
    this.lastSyncedAt,
    this.etag,
  });

  final List<HarvesterMachine> machines;
  final List<UsageHistoryEntry> history;
  final bool isSyncing;
  final String? errorMessage;
  final DateTime? lastSyncedAt;
  final String? etag;

  FleetState copyWith({
    List<HarvesterMachine>? machines,
    List<UsageHistoryEntry>? history,
    bool? isSyncing,
    String? errorMessage,
    bool clearError = false,
    DateTime? lastSyncedAt,
    String? etag,
  }) {
    return FleetState(
      machines: machines ?? this.machines,
      history: history ?? this.history,
      isSyncing: isSyncing ?? this.isSyncing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      etag: etag ?? this.etag,
    );
  }
}

final fleetProvider = NotifierProvider<FleetController, FleetState>(
  FleetController.new,
);

final class FleetController extends Notifier<FleetState> {
  @override
  FleetState build() {
    final auth = ref.watch(authProvider);
    if (auth is AuthAuthenticated) {
      if (auth.initialMachines.isNotEmpty || auth.initialHistory.isNotEmpty) {
        return FleetState(
          machines: auth.initialMachines,
          history: auth.initialHistory,
          lastSyncedAt: DateTime.now(),
        );
      }
      Future.microtask(syncNow);
    }
    return const FleetState();
  }

  String? get _token {
    final auth = ref.read(authProvider);
    return auth is AuthAuthenticated ? auth.token : null;
  }

  Future<void> syncNow({bool forceRefresh = false}) async {
    final token = _token;
    if (token == null || state.isSyncing) return;

    state = state.copyWith(isSyncing: true, clearError: true);
    final result = await ref
        .read(apiClientProvider)
        .sync(token: token, ifNoneMatch: forceRefresh ? null : state.etag);

    switch (result) {
      case ApiSuccess(:final data):
        if (data.notModified) {
          state = state.copyWith(
            isSyncing: false,
            lastSyncedAt: DateTime.now(),
            etag: data.etag,
          );
        } else {
          state = state.copyWith(
            isSyncing: false,
            machines: data.machines,
            history: data.history,
            lastSyncedAt: DateTime.now(),
            etag: data.etag,
          );
        }
      case ApiFailure(:final isUnauthorized, :final message):
        state = state.copyWith(isSyncing: false, errorMessage: message);
        if (isUnauthorized) {
          await ref.read(authProvider.notifier).handleUnauthorized();
        }
    }
  }

  Future<String?> pairMachine({
    required String machineId,
    String? name,
    String? pond,
  }) async {
    final token = _token;
    if (token == null) return 'Not signed in.';

    final cleanId = machineId.trim().toUpperCase();
    final machine = HarvesterMachine(
      id: cleanId,
      name: (name != null && name.trim().isNotEmpty)
          ? name.trim()
          : 'Harvester $cleanId',
      pond: (pond != null && pond.trim().isNotEmpty)
          ? pond.trim()
          : 'Pond Sector',
      status: 'Standby',
      battery: 98,
      signal: 'Strong',
      depth: 1.5,
      waterTemp: 27.0,
      harvestedKg: 0,
      firmware: 'v4.2.1',
    );

    final upsertResult = await ref
        .read(apiClientProvider)
        .upsertMachine(token: token, machine: machine);
    switch (upsertResult) {
      case ApiFailure(:final isUnauthorized, :final message):
        if (isUnauthorized) {
          await ref.read(authProvider.notifier).handleUnauthorized();
        }
        return message;
      case ApiSuccess(:final data):
        await ref
            .read(apiClientProvider)
            .addHistory(
              token: token,
              machineId: data.id,
              machineName: data.name,
              action: 'QR Paired',
              details: 'Paired ${data.name} (${data.id}) at ${data.pond}',
            );
        await syncNow(forceRefresh: true);
        return null;
    }
  }

  Future<String?> clearHistory() async {
    final token = _token;
    if (token == null) return 'Not signed in.';

    final result = await ref.read(apiClientProvider).clearHistory(token: token);
    switch (result) {
      case ApiSuccess():
        state = state.copyWith(history: const [], clearError: true);
        await syncNow(forceRefresh: true);
        return null;
      case ApiFailure(:final isUnauthorized, :final message):
        if (isUnauthorized) {
          await ref.read(authProvider.notifier).handleUnauthorized();
        }
        return message;
    }
  }
}
