import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';

/// Persists the JWT pair in secure storage only (never SharedPreferences).
class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _accessKey = 'qc_access_token';
  static const String _refreshKey = 'qc_refresh_token';

  final FlutterSecureStorage _storage;

  Future<TokenPair?> read() async {
    try {
      final access = await _storage.read(key: _accessKey);
      final refresh = await _storage.read(key: _refreshKey);
      if (access == null || refresh == null) return null;
      return TokenPair(accessToken: access, refreshToken: refresh);
    } catch (_) {
      // Secure storage is unavailable (e.g. in unit tests): no session.
      return null;
    }
  }

  Future<void> write(TokenPair? tokens) async {
    try {
      if (tokens == null) {
        await _storage.delete(key: _accessKey);
        await _storage.delete(key: _refreshKey);
        return;
      }
      await _storage.write(key: _accessKey, value: tokens.accessToken);
      await _storage.write(key: _refreshKey, value: tokens.refreshToken);
    } catch (_) {
      // Fail soft; the in-memory session still works for this run.
    }
  }
}

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());
