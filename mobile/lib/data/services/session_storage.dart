import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists the auth token in the platform keystore / keychain.
class SessionStorage {
  SessionStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _tokenKey = 'auth_token';
  static const _emailKey = 'last_email';

  Future<String?> readToken() => _safe(() => _storage.read(key: _tokenKey));

  Future<void> saveToken(String token) =>
      _safe(() => _storage.write(key: _tokenKey, value: token));

  Future<void> clearToken() => _safe(() => _storage.delete(key: _tokenKey));

  Future<String?> readLastEmail() => _safe(() => _storage.read(key: _emailKey));

  Future<void> saveLastEmail(String email) =>
      _safe(() => _storage.write(key: _emailKey, value: email));

  /// Secure storage can throw on some devices (e.g. after a keystore reset).
  /// A storage failure should never block sign-in, so swallow and return null.
  Future<T?> _safe<T>(Future<T?> Function() op) async {
    try {
      return await op();
    } catch (_) {
      return null;
    }
  }
}
