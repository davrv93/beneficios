import 'package:flutter/foundation.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';

class MobileThemeProvider extends ChangeNotifier {
  MobileThemeConfig config = MobileThemeConfig.fallback();
  bool cargando = false;
  String? error;

  Future<void> cargarDesdeAdmin() async {
    cargando = true;
    error = null;
    notifyListeners();

    final endpoints = <String>[
      '/mobile/theme',
      '/app/theme',
      '/settings/mobile-theme',
      '/admin/mobile-theme/current',
      '/admin/theme/current',
    ];

    for (final endpoint in endpoints) {
      try {
        final response = await ApiClient().dio.get(endpoint);
        config = MobileThemeConfig.fromJson(response.data);
        cargando = false;
        notifyListeners();
        return;
      } catch (_) {
        // Intentamos el siguiente endpoint. Si ninguno existe, fallback institucional.
      }
    }

    cargando = false;
    error = 'Tema remoto no disponible. Usando tema institucional.';
    config = MobileThemeConfig.fallback();
    notifyListeners();
  }
}
