import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted credential storage backed by Android Keystore / iOS Keychain.
///
/// Secrets are strictly keyed by [serverId] and never stored inside plain
/// `SharedPreferences` JSON profiles.
class SecureVault {
  SecureVault([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
            ),
          );

  final FlutterSecureStorage _storage;

  static String _apiKeyKey(String serverId) => 'komari_api_key_$serverId';
  static String _sessionKey(String serverId) => 'komari_session_$serverId';

  Future<String?> readApiKey(String serverId) async {
    final v = await _storage.read(key: _apiKeyKey(serverId));
    return (v == null || v.trim().isEmpty) ? null : v.trim();
  }

  Future<void> writeApiKey(String serverId, String? apiKey) async {
    final trimmed = apiKey?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _storage.delete(key: _apiKeyKey(serverId));
    } else {
      await _storage.write(key: _apiKeyKey(serverId), value: trimmed);
    }
  }

  Future<String?> readSessionToken(String serverId) async {
    final v = await _storage.read(key: _sessionKey(serverId));
    return (v == null || v.trim().isEmpty) ? null : v.trim();
  }

  Future<void> writeSessionToken(String serverId, String? token) async {
    final trimmed = token?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _storage.delete(key: _sessionKey(serverId));
    } else {
      await _storage.write(key: _sessionKey(serverId), value: trimmed);
    }
  }

  Future<void> deleteAllForServer(String serverId) async {
    await Future.wait([
      _storage.delete(key: _apiKeyKey(serverId)),
      _storage.delete(key: _sessionKey(serverId)),
    ]);
  }
}

/// In-memory [SecureVault] stub useful for unit tests.
class MemorySecureVault extends SecureVault {
  final Map<String, String> _mem = {};

  @override
  Future<String?> readApiKey(String serverId) async => _mem['api_$serverId'];

  @override
  Future<void> writeApiKey(String serverId, String? apiKey) async {
    if (apiKey == null || apiKey.trim().isEmpty) {
      _mem.remove('api_$serverId');
    } else {
      _mem['api_$serverId'] = apiKey.trim();
    }
  }

  @override
  Future<String?> readSessionToken(String serverId) async =>
      _mem['sess_$serverId'];

  @override
  Future<void> writeSessionToken(String serverId, String? token) async {
    if (token == null || token.trim().isEmpty) {
      _mem.remove('sess_$serverId');
    } else {
      _mem['sess_$serverId'] = token.trim();
    }
  }

  @override
  Future<void> deleteAllForServer(String serverId) async {
    _mem.remove('api_$serverId');
    _mem.remove('sess_$serverId');
  }
}
