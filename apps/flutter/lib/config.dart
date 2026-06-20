/// Configuración de endpoints del Programa de Fidelidad UPeU.
///
/// En desarrollo, si se ejecuta en el emulador Android, 'localhost'
/// debe reemplazarse por 10.0.2.2 (alias del host desde el emulador).
/// Para dispositivo físico, usar la IP LAN de la máquina que corre
/// docker-compose, puerto del proxy (39080).
class AppConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:39080',
  );

  static String get apiUrl => '$baseUrl/api';
  static String get socketUrl => baseUrl;
  static const String socketPath = '/socket.io';

  static const String oauthFlutterClientId = String.fromEnvironment(
    'OAUTH_FLUTTER_CLIENT_ID',
    defaultValue: 'flutter-fidelidad-app',
  );
}
