import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Guarda si el onboarding ya fue visto, para no repetirlo en cada
/// arranque de la app. Reutiliza flutter_secure_storage (ya es
/// dependencia del proyecto) en vez de sumar shared_preferences solo
/// para esta bandera.
class OnboardingStorage {
  static const _storage = FlutterSecureStorage();
  static const _key = 'onboarding_visto_v1';

  static Future<bool> yaVisto() async {
    final value = await _storage.read(key: _key);
    return value == 'true';
  }

  static Future<void> marcarVisto() async {
    await _storage.write(key: _key, value: 'true');
  }
}
