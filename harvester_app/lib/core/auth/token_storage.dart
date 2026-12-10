import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persistence contract for JWT session tokens and server endpoint URL.
abstract interface class SessionStorage {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();

  Future<String?> readBaseUrl();
  Future<void> writeBaseUrl(String url);
}

/// Hardware-backed secure storage implementation via `flutter_secure_storage`.
final class SecureSessionStorage implements SessionStorage {
  SecureSessionStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _tokenKey = 'hydroreap_jwt_token';
  static const String _baseUrlKey = 'hydroreap_api_base_url';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() => _storage.read(key: _tokenKey);

  @override
  Future<void> writeToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> deleteToken() => _storage.delete(key: _tokenKey);

  @override
  Future<String?> readBaseUrl() => _storage.read(key: _baseUrlKey);

  @override
  Future<void> writeBaseUrl(String url) =>
      _storage.write(key: _baseUrlKey, value: url);
}
