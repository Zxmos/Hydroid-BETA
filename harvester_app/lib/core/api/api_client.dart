import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:http/http.dart' as http;

import '../models/harvester_machine.dart';
import '../models/operator_user.dart';
import '../models/usage_history_entry.dart';
import 'api_result.dart';

final class AuthPayload {
  const AuthPayload({
    required this.token,
    required this.user,
    this.machines = const [],
    this.history = const [],
  });

  final String token;
  final OperatorUser user;
  final List<HarvesterMachine> machines;
  final List<UsageHistoryEntry> history;
}

final class SyncPayload {
  const SyncPayload({
    required this.notModified,
    this.etag,
    this.machines = const [],
    this.history = const [],
  });

  final bool notModified;
  final String? etag;
  final List<HarvesterMachine> machines;
  final List<UsageHistoryEntry> history;
}

/// Top-level helper for isolate JSON parsing on large payloads.
Map<String, Object?> _decodeJsonObject(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, Object?>) {
    return decoded;
  }
  throw const FormatException('Expected a JSON object response.');
}

/// Pooled HTTP API client for the HydroReap Node.js + SQLite backend.
final class HydroReapApiClient {
  HydroReapApiClient({
    required http.Client client,
    required String baseUrl,
    Duration timeout = const Duration(seconds: 12),
  }) : _client = client,
       _baseUrl = baseUrl,
       _timeout = timeout;

  final http.Client _client;
  final Duration _timeout;
  String _baseUrl;

  String get baseUrl => _baseUrl;

  void updateBaseUrl(String nextBaseUrl) {
    _baseUrl = nextBaseUrl;
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Future<Map<String, Object?>> _parseBody(String raw) {
    if (raw.length > 16384) {
      return Isolate.run(() => _decodeJsonObject(raw));
    }
    return Future.value(_decodeJsonObject(raw));
  }

  ApiFailure<T> _failureFromResponse<T>(
    http.Response response,
    Map<String, Object?>? body,
  ) {
    final errorMsg = body?['error']?.toString();
    return ApiFailure<T>(
      message: (errorMsg != null && errorMsg.isNotEmpty)
          ? errorMsg
          : 'Server returned status ${response.statusCode}',
      statusCode: response.statusCode,
      isUnauthorized: response.statusCode == 401,
    );
  }

  Future<ApiResult<AuthPayload>> login({
    required String emailOrId,
    required String password,
  }) async {
    try {
      final response = await _client
          .post(
            _uri('/api/login'),
            headers: const {
              HttpHeaders.contentTypeHeader: 'application/json; charset=UTF-8',
              HttpHeaders.acceptHeader: 'application/json',
            },
            body: jsonEncode({
              'emailOrId': emailOrId.trim(),
              'password': password,
            }),
          )
          .timeout(_timeout);

      final json = await _parseBody(response.body);
      if (response.statusCode != 200) {
        return _failureFromResponse(response, json);
      }

      return ApiSuccess(
        AuthPayload(
          token: (json['token'] ?? '').toString(),
          user: OperatorUser.fromJson(
            (json['user'] as Map<String, Object?>?) ?? const {},
          ),
          machines: _parseMachinesList(json['machines']),
          history: _parseHistoryList(json['history']),
        ),
      );
    } on TimeoutException {
      return const ApiFailure(
        message: 'Connection timed out while signing in.',
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      return ApiFailure(
        message: 'Cannot reach server: ${e.message}',
        isNetworkError: true,
      );
    } on FormatException {
      return const ApiFailure(message: 'Invalid response from server.');
    }
  }

  Future<ApiResult<AuthPayload>> register({
    required String name,
    required String farm,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client
          .post(
            _uri('/api/register'),
            headers: const {
              HttpHeaders.contentTypeHeader: 'application/json; charset=UTF-8',
              HttpHeaders.acceptHeader: 'application/json',
            },
            body: jsonEncode({
              'name': name.trim(),
              'farm': farm.trim(),
              'email': email.trim(),
              'password': password,
            }),
          )
          .timeout(_timeout);

      final json = await _parseBody(response.body);
      if (response.statusCode != 201 && response.statusCode != 200) {
        return _failureFromResponse(response, json);
      }

      return ApiSuccess(
        AuthPayload(
          token: (json['token'] ?? '').toString(),
          user: OperatorUser.fromJson(
            (json['user'] as Map<String, Object?>?) ?? const {},
          ),
        ),
      );
    } on TimeoutException {
      return const ApiFailure(
        message: 'Connection timed out while registering.',
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      return ApiFailure(
        message: 'Cannot reach server: ${e.message}',
        isNetworkError: true,
      );
    } on FormatException {
      return const ApiFailure(message: 'Invalid response from server.');
    }
  }

  Future<ApiResult<SyncPayload>> sync({
    required String token,
    String? ifNoneMatch,
  }) async {
    try {
      final response = await _client
          .get(
            _uri('/api/sync'),
            headers: {
              HttpHeaders.authorizationHeader: 'Bearer $token',
              HttpHeaders.acceptHeader: 'application/json',
              if (ifNoneMatch != null) 'If-None-Match': ifNoneMatch,
            },
          )
          .timeout(_timeout);

      if (response.statusCode == 304) {
        return ApiSuccess(
          SyncPayload(
            notModified: true,
            etag: response.headers['etag'] ?? ifNoneMatch,
          ),
        );
      }

      final json = await _parseBody(response.body);
      if (response.statusCode != 200) {
        return _failureFromResponse(response, json);
      }

      return ApiSuccess(
        SyncPayload(
          notModified: false,
          etag: response.headers['etag'],
          machines: _parseMachinesList(json['machines']),
          history: _parseHistoryList(json['history']),
        ),
      );
    } on TimeoutException {
      return const ApiFailure(
        message: 'Sync timed out. Check your connection.',
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      return ApiFailure(
        message: 'Offline or server unreachable: ${e.message}',
        isNetworkError: true,
      );
    } on FormatException {
      return const ApiFailure(message: 'Invalid sync payload from server.');
    }
  }

  Future<ApiResult<HarvesterMachine>> upsertMachine({
    required String token,
    required HarvesterMachine machine,
  }) async {
    try {
      final response = await _client
          .post(
            _uri('/api/machines'),
            headers: {
              HttpHeaders.authorizationHeader: 'Bearer $token',
              HttpHeaders.contentTypeHeader: 'application/json; charset=UTF-8',
              HttpHeaders.acceptHeader: 'application/json',
            },
            body: jsonEncode(machine.toJson()),
          )
          .timeout(_timeout);

      final json = await _parseBody(response.body);
      if (response.statusCode != 200) {
        return _failureFromResponse(response, json);
      }
      return ApiSuccess(
        HarvesterMachine.fromJson(
          (json['machine'] as Map<String, Object?>?) ?? const {},
        ),
      );
    } on TimeoutException {
      return const ApiFailure(
        message: 'Timed out saving machine.',
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      return ApiFailure(
        message: 'Cannot reach server: ${e.message}',
        isNetworkError: true,
      );
    } on FormatException {
      return const ApiFailure(message: 'Invalid machine response from server.');
    }
  }

  Future<ApiResult<UsageHistoryEntry>> addHistory({
    required String token,
    required String machineId,
    required String machineName,
    required String action,
    required String details,
  }) async {
    try {
      final response = await _client
          .post(
            _uri('/api/history'),
            headers: {
              HttpHeaders.authorizationHeader: 'Bearer $token',
              HttpHeaders.contentTypeHeader: 'application/json; charset=UTF-8',
              HttpHeaders.acceptHeader: 'application/json',
            },
            body: jsonEncode({
              'machineId': machineId,
              'machineName': machineName,
              'action': action,
              'details': details,
            }),
          )
          .timeout(_timeout);

      final json = await _parseBody(response.body);
      if (response.statusCode != 201 && response.statusCode != 200) {
        return _failureFromResponse(response, json);
      }
      return ApiSuccess(
        UsageHistoryEntry.fromJson(
          (json['entry'] as Map<String, Object?>?) ?? const {},
        ),
      );
    } on TimeoutException {
      return const ApiFailure(
        message: 'Timed out recording usage event.',
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      return ApiFailure(
        message: 'Cannot reach server: ${e.message}',
        isNetworkError: true,
      );
    } on FormatException {
      return const ApiFailure(message: 'Invalid history response from server.');
    }
  }

  Future<ApiResult<void>> clearHistory({required String token}) async {
    try {
      final response = await _client
          .delete(
            _uri('/api/history'),
            headers: {
              HttpHeaders.authorizationHeader: 'Bearer $token',
              HttpHeaders.acceptHeader: 'application/json',
            },
          )
          .timeout(_timeout);

      if (response.statusCode != 200) {
        final json = response.body.isNotEmpty
            ? await _parseBody(response.body)
            : null;
        return _failureFromResponse(response, json);
      }
      return const ApiSuccess(null);
    } on TimeoutException {
      return const ApiFailure(
        message: 'Timed out clearing history.',
        isNetworkError: true,
      );
    } on SocketException catch (e) {
      return ApiFailure(
        message: 'Cannot reach server: ${e.message}',
        isNetworkError: true,
      );
    } on FormatException {
      return const ApiFailure(message: 'Invalid response from server.');
    }
  }

  static List<HarvesterMachine> _parseMachinesList(Object? raw) {
    if (raw is! List<Object?>) return const [];
    return raw
        .whereType<Map<String, Object?>>()
        .map(HarvesterMachine.fromJson)
        .toList(growable: false);
  }

  static List<UsageHistoryEntry> _parseHistoryList(Object? raw) {
    if (raw is! List<Object?>) return const [];
    return raw
        .whereType<Map<String, Object?>>()
        .map(UsageHistoryEntry.fromJson)
        .toList(growable: false);
  }
}
