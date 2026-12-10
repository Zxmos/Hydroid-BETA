import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'api/api_client.dart';
import 'api/api_config.dart';
import 'auth/token_storage.dart';

/// Single pooled HTTP client kept alive across requests for connection reuse.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final sessionStorageProvider = Provider<SessionStorage>(
  (ref) => SecureSessionStorage(),
);

final baseUrlProvider = NotifierProvider<BaseUrlNotifier, String>(
  BaseUrlNotifier.new,
);

final class BaseUrlNotifier extends Notifier<String> {
  @override
  String build() => ApiConfig.defaultBaseUrl;

  Future<void> loadSaved() async {
    final saved = await ref.read(sessionStorageProvider).readBaseUrl();
    if (saved != null && ApiConfig.isValidHttpUrl(saved)) {
      final normalized = ApiConfig.normalizeBaseUrl(saved);
      state = normalized;
      ref.read(apiClientProvider).updateBaseUrl(normalized);
    }
  }

  Future<void> setBaseUrl(String rawUrl) async {
    final normalized = ApiConfig.normalizeBaseUrl(rawUrl);
    state = normalized;
    ref.read(apiClientProvider).updateBaseUrl(normalized);
    await ref.read(sessionStorageProvider).writeBaseUrl(normalized);
  }
}

final apiClientProvider = Provider<HydroReapApiClient>((ref) {
  return HydroReapApiClient(
    client: ref.read(httpClientProvider),
    baseUrl: ref.read(baseUrlProvider),
  );
});
