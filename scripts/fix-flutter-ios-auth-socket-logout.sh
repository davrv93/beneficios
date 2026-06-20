#!/usr/bin/env bash
set -euo pipefail

FLUTTER_DIR="apps/flutter"

echo "== Patch Flutter iOS: Socket + 401 + Logout =="

if [ ! -d "$FLUTTER_DIR/lib" ]; then
  echo "ERROR: no encuentro $FLUTTER_DIR/lib. Ejecuta desde la raíz de upeu-fidelidad."
  exit 1
fi

cd "$FLUTTER_DIR"

STAMP="$(date +%Y%m%d_%H%M%S)"
mkdir -p "_backups_$STAMP"

backup_file() {
  local f="$1"
  if [ -f "$f" ]; then
    mkdir -p "_backups_$STAMP/$(dirname "$f")"
    cp "$f" "_backups_$STAMP/$f"
  fi
}

backup_file "lib/services/socket_service.dart"
backup_file "lib/providers/wallet_provider.dart"
backup_file "lib/screens/home_shell.dart"
backup_file "lib/screens/redemption/my_coupons_screen.dart"
backup_file "lib/screens/gamification/achievements_screen.dart"
backup_file "lib/screens/notifications/notifications_screen.dart"

echo "== 1. Corrigiendo socket_service.dart =="
cat > lib/services/socket_service.dart <<'DART'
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
DART

echo "== 2. Corrigiendo WalletProvider para no romper si socket falla =="
cat > lib/providers/wallet_provider.dart <<'DART'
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
    await _cargarWallet();
    await _suscribirSocket();
    _iniciarPolling();
  }

  Future<void> _cargarWallet() async {
    try {
      error = null;
      final respuesta = await _api.get('/wallet');
      wallet = respuesta.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        error = 'Sesión expirada. Cierra sesión e ingresa nuevamente.';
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

      socket.on('wallet:saldo_actualizado', (_) => _cargarWallet());
      socket.on('canje:confirmado', (_) => _cargarWallet());

      _socketSuscrito = true;
    } catch (e) {
      debugPrint('Socket no conectado para wallet: $e');
    }
  }

  void _iniciarPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(_intervaloPolling, (_) => _cargarWallet());
  }

  Future<void> refrescarManual() => _cargarWallet();

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }
}
DART

echo "== 3. Agregando botón visible de cerrar sesión en HomeShell =="
cat > lib/screens/home_shell.dart <<'DART'
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/wallet_provider.dart';
import 'wallet/wallet_screen.dart';
import 'catalog/catalog_screen.dart';
import 'redemption/my_coupons_screen.dart';
import 'gamification/achievements_screen.dart';
import 'notifications/notifications_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _indiceActual = 0;

  final _pantallas = const [
    WalletScreen(),
    CatalogScreen(),
    MyCouponsScreen(),
    AchievementsScreen(),
    NotificationsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WalletProvider>().inicializar();
    });
  }

  Future<void> _confirmarLogout() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Deseas cerrar tu sesión actual?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (salir == true && mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _indiceActual, children: _pantallas),
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'logout_fab',
        tooltip: 'Cerrar sesión',
        onPressed: _confirmarLogout,
        child: const Icon(Icons.logout),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _indiceActual,
        onTap: (i) => setState(() => _indiceActual = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet_outlined), label: 'Billetera'),
          BottomNavigationBarItem(icon: Icon(Icons.storefront_outlined), label: 'Catálogo'),
          BottomNavigationBarItem(icon: Icon(Icons.confirmation_number_outlined), label: 'Cupones'),
          BottomNavigationBarItem(icon: Icon(Icons.emoji_events_outlined), label: 'Logros'),
          BottomNavigationBarItem(icon: Icon(Icons.notifications_outlined), label: 'Avisos'),
        ],
      ),
    );
  }
}
DART

echo "== 4. Evitando crash 401 en Mis Cupones =="
python3 - <<'PY'
from pathlib import Path

p = Path("lib/screens/redemption/my_coupons_screen.dart")
txt = p.read_text()

if "package:dio/dio.dart" not in txt:
    txt = txt.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:dio/dio.dart';")

old = """  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final respuesta = await _api.get('/redemption/mis-cupones?estado=${_estados[_tabController.index]}');
    setState(() {
      _cupones = respuesta.data['data'] ?? [];
      _cargando = false;
    });
  }
"""

new = """  Future<void> _cargar() async {
    if (!mounted) return;
    setState(() => _cargando = true);

    try {
      final respuesta = await _api.get('/redemption/mis-cupones?estado=${_estados[_tabController.index]}');
      if (!mounted) return;
      setState(() {
        _cupones = respuesta.data['data'] ?? [];
        _cargando = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _cargando = false);

      if (e.response?.statusCode == 401) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sesión expirada. Cierra sesión e ingresa nuevamente.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _cargando = false);
    }
  }
"""

if old not in txt:
    print("WARN: no encontré bloque exacto _cargar en my_coupons_screen.dart")
else:
    txt = txt.replace(old, new)

p.write_text(txt)
PY

echo "== 5. Evitando crash 401 en Logros =="
python3 - <<'PY'
from pathlib import Path

p = Path("lib/screens/gamification/achievements_screen.dart")
txt = p.read_text()

if "package:dio/dio.dart" not in txt:
    txt = txt.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:dio/dio.dart';")

old = """  Future<void> _cargar() async {
    final nivel = await _api.get('/gamification/nivel');
    final misiones = await _api.get('/gamification/misiones');
    final acciones = await _api.get('/points/actions');
    if (!mounted) return;
    setState(() {
      _progreso = nivel.data;
      _misiones = misiones.data;
      _acciones = acciones.data['items'] ?? [];
    });
  }
"""

new = """  Future<void> _cargar() async {
    try {
      final nivel = await _api.get('/gamification/nivel');
      final misiones = await _api.get('/gamification/misiones');
      final acciones = await _api.get('/points/actions');
      if (!mounted) return;
      setState(() {
        _progreso = nivel.data;
        _misiones = misiones.data;
        _acciones = acciones.data['items'] ?? [];
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _mensaje = e.response?.statusCode == 401
            ? 'Sesión expirada. Cierra sesión e ingresa nuevamente.'
            : 'No se pudo cargar la información de puntos.';
        _progreso ??= {
          'nivel_actual': 'Sin datos',
          'es_nivel_maximo': true,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mensaje = 'No se pudo cargar la información de puntos.';
        _progreso ??= {
          'nivel_actual': 'Sin datos',
          'es_nivel_maximo': true,
        };
      });
    }
  }
"""

if old not in txt:
    print("WARN: no encontré bloque exacto _cargar en achievements_screen.dart")
else:
    txt = txt.replace(old, new)

p.write_text(txt)
PY

echo "== 6. Evitando crash 401 en Notificaciones =="
python3 - <<'PY'
from pathlib import Path

p = Path("lib/screens/notifications/notifications_screen.dart")
txt = p.read_text()

if "package:dio/dio.dart" not in txt:
    txt = txt.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:dio/dio.dart';")

old = """  Future<void> _cargar() async {
    final respuesta = await _api.get('/notifications?per_page=20');
    setState(() {
      _notificaciones = respuesta.data['data'] ?? [];
      _cargando = false;
    });
  }

  void _suscribirTiempoReal() async {
    final socket = await SocketService().conectar();
    socket.on('notificacion:nueva', (_) => _cargar());
  }

  Future<void> _marcarLeida(int id) async {
    await _api.patch('/notifications/$id/leida');
    _cargar();
  }
"""

new = """  Future<void> _cargar() async {
    try {
      final respuesta = await _api.get('/notifications?per_page=20');
      if (!mounted) return;
      setState(() {
        _notificaciones = respuesta.data['data'] ?? [];
        _cargando = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _cargando = false);

      if (e.response?.statusCode == 401) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sesión expirada. Cierra sesión e ingresa nuevamente.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _cargando = false);
    }
  }

  void _suscribirTiempoReal() async {
    try {
      final socket = await SocketService().conectar();
      socket.off('notificacion:nueva');
      socket.on('notificacion:nueva', (_) => _cargar());
    } catch (_) {
      // Si no hay token o el socket falla, la pantalla sigue funcionando por HTTP.
    }
  }

  Future<void> _marcarLeida(int id) async {
    try {
      await _api.patch('/notifications/$id/leida');
      await _cargar();
    } catch (_) {}
  }
"""

if old not in txt:
    print("WARN: no encontré bloque exacto en notifications_screen.dart")
else:
    txt = txt.replace(old, new)

p.write_text(txt)
PY

echo "== 7. Validando análisis Dart =="
flutter analyze || true

echo "== 8. Reinstalando en iOS Simulator =="
flutter clean
flutter pub get

echo ""
echo "LISTO."
echo "Ahora ejecuta:"
echo "flutter run -d 1FF988E4-79C4-4DF0-9E5A-233E8B039DFA --dart-define=API_BASE_URL=http://localhost:39080"
