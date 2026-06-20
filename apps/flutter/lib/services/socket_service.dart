import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config.dart';
import 'token_storage.dart';

class SocketService {
  static final SocketService _instancia = SocketService._interno();
  factory SocketService() => _instancia;
  SocketService._interno();

  io.Socket? _socket;

  Future<io.Socket> conectar() async {
    if (_socket != null && _socket!.connected) {
      return _socket!;
    }

    final token = await TokenStorage.obtenerAccessToken();
    if (token == null || token.isEmpty) {
      throw StateError('No hay token OAuth para abrir Socket.IO.');
    }

    _socket?.disconnect();
    _socket?.dispose();

    _socket = io.io(
      AppConfig.socketUrl,
      io.OptionBuilder()
          .setPath(AppConfig.socketPath)
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': token})
          .enableReconnection()
          .setReconnectionAttempts(999999)
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(5000)
          .build(),
    );

    _socket!.connect();
    return _socket!;
  }

  void desconectar() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }

  io.Socket? get socket => _socket;
}
