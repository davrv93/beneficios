import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  static const _storage = FlutterSecureStorage();

  static const _keyAccess = 'fidelidad_access_token';
  static const _keyRefresh = 'fidelidad_refresh_token';

  static Future<void> guardarTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    await _storage.write(key: _keyAccess, value: accessToken);

    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: _keyRefresh, value: refreshToken);
    } else {
      await _storage.delete(key: _keyRefresh);
    }
  }

  static Future<String?> obtenerAccessToken() => _storage.read(key: _keyAccess);
  static Future<String?> obtenerRefreshToken() => _storage.read(key: _keyRefresh);

  static Future<void> limpiar() async {
    await _storage.delete(key: _keyAccess);
    await _storage.delete(key: _keyRefresh);

    // Refuerzo para iOS Keychain: limpia cualquier residuo de la app.
    await _storage.deleteAll();
  }
}
