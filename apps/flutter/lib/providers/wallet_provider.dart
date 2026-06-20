import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../services/api_client.dart';
import '../services/socket_service.dart';

class WalletProvider extends ChangeNotifier {
  final _api = ApiClient().dio;

  Map<String, dynamic>? wallet;
  bool cargando = true;
  String? error;
  Timer? _pollingTimer;
  bool _socketSuscrito = false;

  static const _intervaloPolling = Duration(seconds: 30);

  Future<void> inicializar() async {
    await cargarWallet();
    await _suscribirSocket();
    _iniciarPolling();
  }

  Future<void> cargarWallet() async {
    try {
      error = null;
      final respuesta = await _api.get('/wallet');
      wallet = Map<String, dynamic>.from(respuesta.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        error = 'Sesión expirada. Ingresa nuevamente.';
      } else {
        error = 'No se pudo cargar la billetera.';
      }
      debugPrint('Error cargando billetera: $e');
    } catch (e) {
      error = 'No se pudo cargar la billetera.';
      debugPrint('Error cargando billetera: $e');
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  Future<void> _suscribirSocket() async {
    if (_socketSuscrito) return;

    try {
      final socket = await SocketService().conectar();
      socket.off('wallet:saldo_actualizado');
      socket.off('canje:confirmado');

      socket.on('wallet:saldo_actualizado', (_) => cargarWallet());
      socket.on('canje:confirmado', (_) => cargarWallet());

      _socketSuscrito = true;
    } catch (e) {
      debugPrint('Socket wallet no conectado: $e');
    }
  }

  void _iniciarPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(_intervaloPolling, (_) => cargarWallet());
  }

  Future<void> refrescarManual() => cargarWallet();

  void detener() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _socketSuscrito = false;
  }

  @override
  void dispose() {
    detener();
    super.dispose();
  }
}
