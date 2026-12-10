import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_result.dart';
import '../../core/models/harvester_machine.dart';
import '../../core/models/operator_user.dart';
import '../../core/models/usage_history_entry.dart';
import '../../core/providers.dart';

/// Authentication session states matched exhaustively with Dart 3 patterns.
sealed class AuthState {
  const AuthState();
}

final class AuthInitializing extends AuthState {
  const AuthInitializing();
}

final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({this.errorMessage});

  final String? errorMessage;
}

final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated({
    required this.token,
    this.user,
    this.initialMachines = const [],
    this.initialHistory = const [],
  });

  final String token;
  final OperatorUser? user;
  final List<HarvesterMachine> initialMachines;
  final List<UsageHistoryEntry> initialHistory;
}

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

final class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(restoreSession);
    return const AuthInitializing();
  }

  Future<void> restoreSession() async {
    await ref.read(baseUrlProvider.notifier).loadSaved();
    final storage = ref.read(sessionStorageProvider);
    final token = await storage.readToken();
    if (token == null || token.isEmpty) {
      state = const AuthUnauthenticated();
      return;
    }

    // Validate stored JWT with the server; keep session usable if offline.
    final result = await ref.read(apiClientProvider).sync(token: token);
    switch (result) {
      case ApiSuccess(:final data):
        state = AuthAuthenticated(
          token: token,
          initialMachines: data.machines,
          initialHistory: data.history,
        );
      case ApiFailure(:final isUnauthorized, :final message):
        if (isUnauthorized) {
          await storage.deleteToken();
          state = const AuthUnauthenticated(
            errorMessage: 'Session expired. Please sign in again.',
          );
        } else {
          // Offline or unreachable server: keep token so user can retry sync.
          state = AuthAuthenticated(token: token);
          debugPrint('[HydroReap] Session restore sync deferred: $message');
        }
    }
  }

  Future<String?> login({
    required String emailOrId,
    required String password,
  }) async {
    final result = await ref
        .read(apiClientProvider)
        .login(emailOrId: emailOrId, password: password);
    switch (result) {
      case ApiSuccess(:final data):
        await ref.read(sessionStorageProvider).writeToken(data.token);
        state = AuthAuthenticated(
          token: data.token,
          user: data.user,
          initialMachines: data.machines,
          initialHistory: data.history,
        );
        return null;
      case ApiFailure(:final message):
        return message;
    }
  }

  Future<String?> register({
    required String name,
    required String farm,
    required String email,
    required String password,
  }) async {
    final result = await ref
        .read(apiClientProvider)
        .register(name: name, farm: farm, email: email, password: password);
    switch (result) {
      case ApiSuccess(:final data):
        await ref.read(sessionStorageProvider).writeToken(data.token);
        state = AuthAuthenticated(token: data.token, user: data.user);
        return null;
      case ApiFailure(:final message):
        return message;
    }
  }

  Future<void> handleUnauthorized() async {
    await ref.read(sessionStorageProvider).deleteToken();
    state = const AuthUnauthenticated(
      errorMessage: 'Your session expired (12h limit). Please sign in again.',
    );
  }

  Future<void> logout() async {
    await ref.read(sessionStorageProvider).deleteToken();
    state = const AuthUnauthenticated();
  }
}

/// Bridges Riverpod auth transitions into GoRouter's `refreshListenable`.
final authListenableProvider = Provider<ValueNotifier<AuthState>>((ref) {
  final notifier = ValueNotifier<AuthState>(ref.read(authProvider));
  ref.listen<AuthState>(authProvider, (_, next) {
    notifier.value = next;
  });
  ref.onDispose(notifier.dispose);
  return notifier;
});
