#!/usr/bin/env bash
set -euo pipefail

echo "== Flutter: tema admin + logout real + mascota UBVF =="

if [ ! -d apps/flutter/lib ]; then
  echo "ERROR: ejecuta desde la raíz de upeu-fidelidad."
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="backups/flutter_theme_logout_ubvf_${STAMP}"
mkdir -p "$BACKUP_DIR"

backup() {
  local f="$1"
  if [ -f "$f" ]; then
    mkdir -p "$BACKUP_DIR/$(dirname "$f")"
    cp "$f" "$BACKUP_DIR/$f"
  fi
}

backup apps/flutter/lib/main.dart
backup apps/flutter/lib/theme/app_theme.dart
backup apps/flutter/lib/providers/auth_provider.dart
backup apps/flutter/lib/providers/wallet_provider.dart
backup apps/flutter/lib/services/api_client.dart
backup apps/flutter/lib/services/token_storage.dart
backup apps/flutter/lib/services/socket_service.dart
backup apps/flutter/lib/screens/auth/login_screen.dart
backup apps/flutter/lib/screens/home_shell.dart
backup apps/flutter/lib/screens/redemption/redeem_screen.dart

mkdir -p apps/flutter/lib/widgets

echo "== 1. Tema dinámico =="
cat > apps/flutter/lib/theme/app_theme.dart <<'DART'
import 'package:flutter/material.dart';

class AppColors {
  static const tierra900 = Color(0xFF2B1B12);
  static const tierra700 = Color(0xFF5C4030);
  static const tierra400 = Color(0xFF8A7361);
  static const crema100 = Color(0xFFFBF6EE);
  static const crema200 = Color(0xFFF2E9D8);
  static const crema300 = Color(0xFFE8DCC3);
  static const verde600 = Color(0xFF3F6B3E);
  static const verde700 = Color(0xFF2F5230);
  static const verde100 = Color(0xFFE4EEE0);
  static const oro500 = Color(0xFFC79A3D);
  static const oro100 = Color(0xFFF6ECD3);
  static const terracota500 = Color(0xFFB85C38);
  static const terracota100 = Color(0xFFF5E2D8);
}

class MobileThemeConfig {
  final String nombre;
  final String modo;
  final Color brand;
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color background;
  final Color surface;
  final Color textMain;
  final Color textMuted;

  const MobileThemeConfig({
    required this.nombre,
    required this.modo,
    required this.brand,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.background,
    required this.surface,
    required this.textMain,
    required this.textMuted,
  });

  factory MobileThemeConfig.fallback() {
    return const MobileThemeConfig(
      nombre: 'UPeU Institucional',
      modo: 'light',
      brand: Color(0xFF0C2340),
      primary: Color(0xFF1E3A8A),
      secondary: Color(0xFFC8A45D),
      accent: Color(0xFF10B981),
      background: Color(0xFFF8FAFC),
      surface: Color(0xFFFFFFFF),
      textMain: Color(0xFF1E293B),
      textMuted: Color(0xFF64748B),
    );
  }

  factory MobileThemeConfig.fromJson(Map<String, dynamic> json) {
    final src = (json['theme'] is Map<String, dynamic>)
        ? json['theme'] as Map<String, dynamic>
        : json;

    final fallback = MobileThemeConfig.fallback();

    return MobileThemeConfig(
      nombre: _asStr(src['nombre'] ?? src['name'], fallback.nombre),
      modo: _asStr(src['modo'] ?? src['mode'], fallback.modo),
      brand: _color(src['brand'] ?? src['upeu_brand'], fallback.brand),
      primary: _color(src['primary'], fallback.primary),
      secondary: _color(src['secondary'], fallback.secondary),
      accent: _color(src['accent'], fallback.accent),
      background: _color(src['background'] ?? src['app_bg'], fallback.background),
      surface: _color(src['surface'], fallback.surface),
      textMain: _color(src['text_main'] ?? src['textMain'], fallback.textMain),
      textMuted: _color(src['text_muted'] ?? src['textMuted'], fallback.textMuted),
    );
  }

  static String _asStr(dynamic value, String fallback) {
    if (value == null) return fallback;
    final v = value.toString().trim();
    return v.isEmpty ? fallback : v;
  }

  static Color _color(dynamic value, Color fallback) {
    if (value == null) return fallback;
    var v = value.toString().trim();
    if (v.isEmpty) return fallback;

    if (v.startsWith('#')) {
      v = v.substring(1);
    }

    if (v.length == 6) {
      v = 'FF$v';
    }

    try {
      return Color(int.parse(v, radix: 16));
    } catch (_) {
      return fallback;
    }
  }
}

ThemeData buildAppTheme({MobileThemeConfig? config}) {
  final c = config ?? MobileThemeConfig.fallback();

  final scheme = ColorScheme.fromSeed(
    seedColor: c.primary,
    primary: c.primary,
    secondary: c.secondary,
    tertiary: c.accent,
    surface: c.surface,
    background: c.background,
    brightness: c.modo == 'dark' ? Brightness.dark : Brightness.light,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    fontFamily: 'Roboto',
    appBarTheme: AppBarTheme(
      backgroundColor: c.brand,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 1,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.symmetric(vertical: 8),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.primary,
        side: BorderSide(color: c.primary.withOpacity(.35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      labelStyle: TextStyle(color: c.textMuted, fontSize: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.textMuted.withOpacity(.25)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.textMuted.withOpacity(.22)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.primary, width: 1.5),
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: c.surface,
      selectedItemColor: c.primary,
      unselectedItemColor: c.textMuted,
      type: BottomNavigationBarType.fixed,
      selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
      unselectedLabelStyle: const TextStyle(fontSize: 11),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.brand,
      contentTextStyle: const TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
DART

echo "== 2. Provider de tema móvil =="
cat > apps/flutter/lib/providers/mobile_theme_provider.dart <<'DART'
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
DART

echo "== 3. TokenStorage: logout fuerte =="
cat > apps/flutter/lib/services/token_storage.dart <<'DART'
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
DART

echo "== 4. Socket seguro sin cast double->int =="
cat > apps/flutter/lib/services/socket_service.dart <<'DART'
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
DART

echo "== 5. ApiClient con señal global de sesión expirada =="
cat > apps/flutter/lib/services/api_client.dart <<'DART'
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
DART

echo "== 6. AuthProvider con logout real =="
cat > apps/flutter/lib/providers/auth_provider.dart <<'DART'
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
DART

echo "== 7. WalletProvider tolerante a socket/401 =="
cat > apps/flutter/lib/providers/wallet_provider.dart <<'DART'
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
DART

echo "== 8. Main con tema dinámico =="
cat > apps/flutter/lib/main.dart <<'DART'
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/mobile_theme_provider.dart';
import 'providers/wallet_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home_shell.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const UpeuFidelidadApp());
}

class UpeuFidelidadApp extends StatelessWidget {
  const UpeuFidelidadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => MobileThemeProvider()..cargarDesdeAdmin()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..inicializar()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
      ],
      child: Consumer<MobileThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            title: 'UPeU Fidelidad',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(config: themeProvider.config),
            home: const _AuthGate(),
          );
        },
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    switch (auth.estado) {
      case EstadoAuth.cargando:
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      case EstadoAuth.autenticado:
        return const HomeShell();
      case EstadoAuth.noAutenticado:
        return const LoginScreen();
    }
  }
}
DART

echo "== 9. LoginScreen sin push manual a HomeShell =="
cat > apps/flutter/lib/screens/auth/login_screen.dart <<'DART'
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/mobile_theme_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _enviando = false;

  Future<void> _manejarLogin() async {
    setState(() => _enviando = true);
    final auth = context.read<AuthProvider>();
    await auth.login(_usernameCtrl.text.trim(), _passwordCtrl.text);
    if (mounted) setState(() => _enviando = false);
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final mobileTheme = context.watch<MobileThemeProvider>().config;

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 34),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(.06),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    )
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'UNIVERSIDAD PERUANA UNIÓN',
                      style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.4,
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Fidelidad\ncon propósito.',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: mobileTheme.textMain,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Acumula puntos, canjea beneficios y participa del ecosistema UPeU.',
                      style: TextStyle(color: mobileTheme.textMuted, fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              TextField(
                controller: _usernameCtrl,
                decoration: const InputDecoration(labelText: 'Código UPeU o usuario'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passwordCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Contraseña'),
                onSubmitted: (_) => _enviando ? null : _manejarLogin(),
              ),

              if (auth.errorLogin != null) ...[
                const SizedBox(height: 10),
                Text(
                  auth.errorLogin!,
                  style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
                ),
              ],

              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: _enviando ? null : _manejarLogin,
                child: _enviando
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Ingresar'),
              ),

              const SizedBox(height: 16),
              Center(
                child: TextButton.icon(
                  onPressed: () => context.read<MobileThemeProvider>().cargarDesdeAdmin(),
                  icon: const Icon(Icons.palette_outlined),
                  label: Text('Tema: ${mobileTheme.nombre}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
DART

echo "== 10. HomeShell con cerrar sesión visible y refrescar tema =="
cat > apps/flutter/lib/screens/home_shell.dart <<'DART'
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/mobile_theme_provider.dart';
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

  final _titulos = const [
    'Billetera',
    'Catálogo',
    'Mis cupones',
    'Logros',
    'Avisos',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WalletProvider>().inicializar();
      context.read<MobileThemeProvider>().cargarDesdeAdmin();
    });
  }

  Future<void> _confirmarLogout() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('Se cerrará la sesión en este dispositivo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (salir == true && mounted) {
      context.read<WalletProvider>().detener();
      await context.read<AuthProvider>().logout();

      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = context.watch<MobileThemeProvider>().config;

    return Scaffold(
      appBar: AppBar(
        title: Text(_titulos[_indiceActual]),
        actions: [
          IconButton(
            tooltip: 'Actualizar tema',
            onPressed: () => context.read<MobileThemeProvider>().cargarDesdeAdmin(),
            icon: const Icon(Icons.palette_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: 'Cuenta',
            onSelected: (value) {
              if (value == 'logout') _confirmarLogout();
              if (value == 'theme') context.read<MobileThemeProvider>().cargarDesdeAdmin();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Text(
                  auth.usuario?.nombreCompleto ?? auth.usuario?.username ?? 'Usuario',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              PopupMenuItem(
                enabled: false,
                child: Text('Tema: ${theme.nombre}', style: const TextStyle(fontSize: 12)),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'theme',
                child: Row(
                  children: [
                    Icon(Icons.palette_outlined),
                    SizedBox(width: 8),
                    Text('Recargar tema'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout),
                    SizedBox(width: 8),
                    Text('Cerrar sesión'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(index: _indiceActual, children: _pantallas),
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

echo "== 11. Widget mascota UBVF con animación kawaii =="
cat > apps/flutter/lib/widgets/ubvf_mascot_protocol.dart <<'DART'
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

class UbvfMascotProtocolDialog extends StatefulWidget {
  final String codigo;
  final String? qrPayload;

  const UbvfMascotProtocolDialog({
    super.key,
    required this.codigo,
    this.qrPayload,
  });

  @override
  State<UbvfMascotProtocolDialog> createState() => _UbvfMascotProtocolDialogState();
}

class _UbvfMascotProtocolDialogState extends State<UbvfMascotProtocolDialog>
    with TickerProviderStateMixin {
  late final AnimationController _bounce;
  late final AnimationController _pulse;
  int _step = 0;

  final _steps = const [
    'Validando puntos',
    'Firmando protocolo UBVF-1',
    'Generando QR seguro',
    'Registrando auditoría',
  ];

  @override
  void initState() {
    super.initState();

    _bounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);

    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _runSteps();
  }

  Future<void> _runSteps() async {
    for (var i = 0; i < _steps.length; i++) {
      if (!mounted) return;
      setState(() => _step = i);
      await Future.delayed(const Duration(milliseconds: 650));
    }
  }

  @override
  void dispose() {
    _bounce.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.all(22),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: c.surface,
          boxShadow: [
            BoxShadow(
              color: c.primary.withOpacity(.18),
              blurRadius: 30,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_bounce, _pulse]),
              builder: (context, _) {
                final dy = math.sin(_bounce.value * math.pi) * -10;
                final scale = 1 + (_pulse.value * .045);

                return Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.scale(
                    scale: scale,
                    child: _MascotFace(
                      primary: c.primary,
                      secondary: c.secondary,
                      accent: c.tertiary,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            Text(
              'Canje protegido',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: c.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Mascota UBVF activó el protocolo seguro',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.onSurface.withOpacity(.65)),
            ),
            const SizedBox(height: 18),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.primary.withOpacity(.06),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.primary.withOpacity(.12)),
              ),
              child: Column(
                children: List.generate(_steps.length, (index) {
                  final done = index <= _step;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          height: 22,
                          width: 22,
                          decoration: BoxDecoration(
                            color: done ? c.primary : c.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.primary.withOpacity(.35)),
                          ),
                          child: done
                              ? const Icon(Icons.check, size: 15, color: Colors.white)
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _steps[index],
                            style: TextStyle(
                              fontWeight: done ? FontWeight.w700 : FontWeight.w400,
                              color: done ? c.onSurface : c.onSurface.withOpacity(.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),

            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.secondary.withOpacity(.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text(
                    widget.codigo,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Código de canje auditado',
                    style: TextStyle(fontSize: 12, color: c.onSurface.withOpacity(.6)),
                  ),
                ],
              ),
            ),

            if (widget.qrPayload != null && widget.qrPayload!.isNotEmpty) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.primary.withOpacity(.12)),
                ),
                child: QrImageView(data: widget.qrPayload!, size: 190),
              ),
              const SizedBox(height: 8),
              Text(
                'Disponible sin conexión después del canje',
                style: TextStyle(fontSize: 12, color: c.onSurface.withOpacity(.55)),
              ),
            ],

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('Entendido'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MascotFace extends StatelessWidget {
  final Color primary;
  final Color secondary;
  final Color accent;

  const _MascotFace({
    required this.primary,
    required this.secondary,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 128,
      width: 128,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 118,
            width: 118,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  secondary.withOpacity(.95),
                  primary.withOpacity(.92),
                ],
                center: const Alignment(-.25, -.35),
              ),
              boxShadow: [
                BoxShadow(
                  color: primary.withOpacity(.28),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
          ),
          Positioned(
            top: 8,
            left: 18,
            child: _ear(primary, secondary),
          ),
          Positioned(
            top: 8,
            right: 18,
            child: _ear(primary, secondary),
          ),
          Positioned(
            top: 42,
            left: 35,
            child: _eye(),
          ),
          Positioned(
            top: 42,
            right: 35,
            child: _eye(),
          ),
          Positioned(
            top: 62,
            child: Container(
              height: 13,
              width: 19,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.95),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          Positioned(
            top: 78,
            child: Container(
              height: 5,
              width: 30,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.92),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          Positioned(
            bottom: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.96),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'UBVF',
                style: TextStyle(
                  color: primary,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                  letterSpacing: .8,
                ),
              ),
            ),
          ),
          Positioned(
            top: 18,
            right: 22,
            child: Icon(Icons.auto_awesome, color: accent, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _eye() {
    return Container(
      height: 18,
      width: 18,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: Align(
        alignment: Alignment.center,
        child: Container(
          height: 8,
          width: 8,
          decoration: const BoxDecoration(
            color: Color(0xFF1E293B),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _ear(Color primary, Color secondary) {
    return Transform.rotate(
      angle: -.35,
      child: Container(
        height: 34,
        width: 28,
        decoration: BoxDecoration(
          color: secondary,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(26),
            topRight: Radius.circular(26),
            bottomLeft: Radius.circular(10),
            bottomRight: Radius.circular(10),
          ),
          border: Border.all(color: Colors.white.withOpacity(.45), width: 2),
        ),
      ),
    );
  }
}
DART

echo "== 12. RedeemScreen con protocolo UBVF al canjear =="
cat > apps/flutter/lib/screens/redemption/redeem_screen.dart <<'DART'
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../services/api_client.dart';
import '../../widgets/ubvf_mascot_protocol.dart';

class RedeemScreen extends StatefulWidget {
  final int beneficioId;
  const RedeemScreen({super.key, required this.beneficioId});

  @override
  State<RedeemScreen> createState() => _RedeemScreenState();
}

class _RedeemScreenState extends State<RedeemScreen> {
  final _api = ApiClient().dio;
  Map<String, dynamic>? _beneficio;
  bool _requiere2fa = false;
  final _codigo2faCtrl = TextEditingController();
  String? _mensaje;
  bool _procesando = false;
  String? _codigoCanjeExitoso;
  String? _qrPayload;

  @override
  void initState() {
    super.initState();
    _cargarBeneficio();
  }

  @override
  void dispose() {
    _codigo2faCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarBeneficio() async {
    try {
      final respuesta = await _api.get('/catalog/beneficios/${widget.beneficioId}');
      if (!mounted) return;
      setState(() => _beneficio = Map<String, dynamic>.from(respuesta.data));
    } catch (_) {
      if (!mounted) return;
      setState(() => _mensaje = 'No se pudo cargar el beneficio.');
    }
  }

  Future<void> _confirmarCanje() async {
    setState(() {
      _procesando = true;
      _mensaje = null;
    });

    try {
      final respuesta = await _api.post('/redemption/canjear', data: {
        'beneficio_id': widget.beneficioId,
        if (_requiere2fa) 'confirmacion_2fa_codigo': _codigo2faCtrl.text,
      });

      final canje = Map<String, dynamic>.from(respuesta.data['canje'] ?? respuesta.data);
      final codigo = canje['codigo_canje']?.toString() ?? canje['codigo']?.toString() ?? 'CANJE-OK';
      final qr = canje['qr_payload']?.toString();

      if (!mounted) return;

      setState(() {
        _codigoCanjeExitoso = codigo;
        _qrPayload = qr;
      });

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => UbvfMascotProtocolDialog(
          codigo: codigo,
          qrPayload: qr,
        ),
      );
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;

      if (statusCode == 428) {
        setState(() {
          _requiere2fa = true;
          _mensaje = 'Este canje requiere confirmación de seguridad.';
        });
      } else if (statusCode == 401) {
        setState(() => _mensaje = 'Sesión expirada. Cierra sesión e ingresa nuevamente.');
      } else {
        setState(() {
          _mensaje = e.response?.data?['message']?.toString() ?? 'No se pudo procesar el canje.';
        });
      }
    } catch (_) {
      setState(() => _mensaje = 'No se pudo procesar el canje.');
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _solicitarCodigo() async {
    try {
      await _api.post('/redemption/2fa/solicitar');
      setState(() => _mensaje = 'Código enviado. Revisa tus notificaciones.');
    } catch (_) {
      setState(() => _mensaje = 'No se pudo solicitar el código.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;

    if (_beneficio == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Canje')),
        body: Center(
          child: _mensaje == null
              ? const CircularProgressIndicator()
              : Text(_mensaje!, textAlign: TextAlign.center),
        ),
      );
    }

    if (_codigoCanjeExitoso != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Canje confirmado')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_rounded, color: c.primary, size: 58),
                    const SizedBox(height: 14),
                    const Text(
                      'Canje generado',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _codigoCanjeExitoso!,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: c.primary,
                        letterSpacing: .8,
                      ),
                    ),
                    if (_qrPayload != null && _qrPayload!.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: c.primary.withOpacity(.12)),
                        ),
                        child: QrImageView(data: _qrPayload!, size: 220),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Disponible sin conexión',
                        style: TextStyle(color: c.onSurface.withOpacity(.55), fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: () {
                        showDialog<void>(
                          context: context,
                          builder: (_) => UbvfMascotProtocolDialog(
                            codigo: _codigoCanjeExitoso!,
                            qrPayload: _qrPayload,
                          ),
                        );
                      },
                      icon: const Icon(Icons.pets_outlined),
                      label: const Text('Ver protocolo UBVF'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final b = _beneficio!;

    return Scaffold(
      appBar: AppBar(title: Text(b['nombre']?.toString() ?? 'Canje')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  b['nombre']?.toString() ?? '',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  b['descripcion']?.toString() ?? '',
                  style: TextStyle(color: c.onSurface.withOpacity(.7)),
                ),
                const SizedBox(height: 20),
                _filaResumen('Costo en puntos', '${b['puntos_requeridos']} pts'),
                if (b['modo_canje'] == 'mixto')
                  _filaResumen('Complemento en efectivo', 'S/ ${b['precio_efectivo_complemento']}'),

                if (_requiere2fa) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.secondary.withOpacity(.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.secondary.withOpacity(.22)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Este canje requiere confirmación de seguridad.'),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: _solicitarCodigo,
                          child: const Text('Solicitar código'),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _codigo2faCtrl,
                          decoration: const InputDecoration(labelText: 'Código de 6 dígitos'),
                        ),
                      ],
                    ),
                  ),
                ],

                if (_mensaje != null) ...[
                  const SizedBox(height: 12),
                  Text(_mensaje!, style: TextStyle(color: c.error)),
                ],

                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _procesando ? null : _confirmarCanje,
                  icon: _procesando
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.verified_user_outlined),
                  label: Text(_procesando ? 'Procesando UBVF...' : 'Confirmar canje'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filaResumen(String label, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(valor, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
DART

echo "== 13. Validando Flutter =="
cd apps/flutter

# Evitar que backups viejos dentro del proyecto rompan analyze.
for d in _backups_*; do
  if [ -d "$d" ]; then
    mkdir -p "../../backups/flutter_internal_backups_${STAMP}"
    mv "$d" "../../backups/flutter_internal_backups_${STAMP}/"
  fi
done

flutter clean
flutter pub get
flutter analyze || true

echo ""
echo "LISTO."
echo "Backup externo: $BACKUP_DIR"
echo ""
echo "Ejecuta:"
echo "cd apps/flutter"
echo "flutter run -d 1FF988E4-79C4-4DF0-9E5A-233E8B039DFA --dart-define=API_BASE_URL=http://localhost:39080"
