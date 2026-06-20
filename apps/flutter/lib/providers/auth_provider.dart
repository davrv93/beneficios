import 'package:flutter/foundation.dart';
import '../models/usuario.dart';
import '../services/api_client.dart';
import '../services/socket_service.dart';
import '../services/token_storage.dart';

enum EstadoAuth { cargando, autenticado, noAutenticado }

class AuthProvider extends ChangeNotifier {
  final _api = ApiClient().dio;

  EstadoAuth estado = EstadoAuth.cargando;
  UsuarioFidelidad? usuario;
  String? errorLogin;
  bool cerrandoSesion = false;

  AuthProvider() {
    ApiClient.onSessionExpired = () {
      SocketService().desconectar();
      usuario = null;
      estado = EstadoAuth.noAutenticado;
      notifyListeners();
    };
  }

  Future<void> inicializar() async {
    final token = await TokenStorage.obtenerAccessToken();

    if (token == null || token.isEmpty) {
      usuario = null;
      estado = EstadoAuth.noAutenticado;
      notifyListeners();
      return;
    }

    await cargarPerfil();
  }

  Future<void> cargarPerfil() async {
    try {
      final respuesta = await _api.get('/auth/me');
      final data = respuesta.data['usuario'] ?? respuesta.data['user'] ?? respuesta.data;
      usuario = UsuarioFidelidad.fromJson(Map<String, dynamic>.from(data));
      estado = EstadoAuth.autenticado;

      try {
        await SocketService().conectar();
      } catch (_) {
        // La app puede funcionar sin socket; el polling cubre wallet/notificaciones.
      }
    } catch (_) {
      await TokenStorage.limpiar();
      SocketService().desconectar();
      usuario = null;
      estado = EstadoAuth.noAutenticado;
    }

    notifyListeners();
  }

  Future<bool> login(String username, String password) async {
    errorLogin = null;
    estado = EstadoAuth.cargando;
    notifyListeners();

    try {
      final respuesta = await _api.post('/auth/login', data: {
        'username': username,
        'password': password,
      });

      final access = respuesta.data['access_token']?.toString();
      final refresh = respuesta.data['refresh_token']?.toString();

      if (access == null || access.isEmpty) {
        throw StateError('El backend no devolvió access_token.');
      }

      await TokenStorage.guardarTokens(
        accessToken: access,
        refreshToken: refresh,
      );

      await cargarPerfil();
      return estado == EstadoAuth.autenticado;
    } catch (_) {
      await TokenStorage.limpiar();
      SocketService().desconectar();
      usuario = null;
      estado = EstadoAuth.noAutenticado;
      errorLogin = 'Usuario o contraseña incorrectos.';
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    cerrandoSesion = true;
    notifyListeners();

    try {
      await _api.post('/auth/logout');
    } catch (_) {
      // Aunque el servidor no responda, el logout local debe completarse.
    }

    await TokenStorage.limpiar();
    SocketService().desconectar();

    usuario = null;
    errorLogin = null;
    estado = EstadoAuth.noAutenticado;
    cerrandoSesion = false;
    notifyListeners();
  }
}
