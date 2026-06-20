import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../config.dart';
import 'token_storage.dart';

class ApiClient {
  static final ApiClient _instancia = ApiClient._interno();
  factory ApiClient() => _instancia;

  late final Dio dio;
  bool _refrescando = false;

  static VoidCallback? onSessionExpired;

  ApiClient._interno() {
    dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Content-Type': 'application/json'},
      validateStatus: (status) => status != null && status >= 200 && status < 300,
    ));

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await TokenStorage.obtenerAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        } else {
          options.headers.remove('Authorization');
        }
        handler.next(options);
      },
      onError: (DioException error, handler) async {
        final status = error.response?.statusCode;
        final yaReintentado = error.requestOptions.extra['reintentado'] == true;

        if (status == 401 && !yaReintentado && !_refrescando) {
          _refrescando = true;
          final ok = await _intentarRefrescarToken();
          _refrescando = false;

          if (ok) {
            try {
              final opciones = error.requestOptions;
              opciones.extra['reintentado'] = true;

              final token = await TokenStorage.obtenerAccessToken();
              if (token != null && token.isNotEmpty) {
                opciones.headers['Authorization'] = 'Bearer $token';
              }

              final respuesta = await dio.fetch(opciones);
              return handler.resolve(respuesta);
            } catch (_) {
              await _cerrarSesionPor401();
              return handler.next(error);
            }
          }

          await _cerrarSesionPor401();
        }

        handler.next(error);
      },
    ));
  }

  Future<bool> _intentarRefrescarToken() async {
    try {
      final refreshToken = await TokenStorage.obtenerRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) return false;

      final respuesta = await Dio(BaseOptions(baseUrl: AppConfig.apiUrl)).post(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );

      final access = respuesta.data['access_token']?.toString();
      final refresh = respuesta.data['refresh_token']?.toString();

      if (access == null || access.isEmpty) return false;

      await TokenStorage.guardarTokens(
        accessToken: access,
        refreshToken: refresh,
      );

      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _cerrarSesionPor401() async {
    await TokenStorage.limpiar();
    onSessionExpired?.call();
  }
}
