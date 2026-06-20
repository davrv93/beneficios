#!/usr/bin/env bash
set -euo pipefail

echo "== Fix iOS crash: QR scanner lazy + modo manual =="

if [ ! -d apps/flutter/lib ]; then
  echo "ERROR: ejecuta desde la raíz de upeu-fidelidad."
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="backups/flutter_ios_qr_crash_${STAMP}"
mkdir -p "$BACKUP_DIR"

backup() {
  local f="$1"
  if [ -f "$f" ]; then
    mkdir -p "$BACKUP_DIR/$(dirname "$f")"
    cp "$f" "$BACKUP_DIR/$f"
  fi
}

backup apps/flutter/lib/screens/home_shell.dart
backup apps/flutter/lib/screens/validation/qr_validation_screen.dart
backup apps/flutter/ios/Runner/Info.plist

echo "== 1. Corrigiendo permiso de cámara en Info.plist con PlistBuddy =="
PLIST="apps/flutter/ios/Runner/Info.plist"

/usr/libexec/PlistBuddy -c "Delete :NSCameraUsageDescription" "$PLIST" >/dev/null 2>&1 || true
/usr/libexec/PlistBuddy -c "Add :NSCameraUsageDescription string Se usará la cámara para escanear códigos QR de canje y validar premios." "$PLIST"

plutil -lint "$PLIST"

echo "== 2. HomeShell: crear pantalla QR solo cuando se selecciona la pestaña =="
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
import 'validation/qr_validation_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _indiceActual = 0;

  final _titulos = const [
    'Billetera',
    'Catálogo',
    'Mis cupones',
    'Logros',
    'Validar QR',
    'Avisos',
  ];

  Widget _pantallaActual() {
    switch (_indiceActual) {
      case 0:
        return const WalletScreen();
      case 1:
        return const CatalogScreen();
      case 2:
        return const MyCouponsScreen();
      case 3:
        return const AchievementsScreen();
      case 4:
        return const QrValidationScreen();
      case 5:
        return const NotificationsScreen();
      default:
        return const WalletScreen();
    }
  }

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
      body: _pantallaActual(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _indiceActual,
        onTap: (i) => setState(() => _indiceActual = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet_outlined), label: 'Billetera'),
          BottomNavigationBarItem(icon: Icon(Icons.storefront_outlined), label: 'Catálogo'),
          BottomNavigationBarItem(icon: Icon(Icons.confirmation_number_outlined), label: 'Cupones'),
          BottomNavigationBarItem(icon: Icon(Icons.emoji_events_outlined), label: 'Logros'),
          BottomNavigationBarItem(icon: Icon(Icons.qr_code_scanner_rounded), label: 'Validar'),
          BottomNavigationBarItem(icon: Icon(Icons.notifications_outlined), label: 'Avisos'),
        ],
      ),
    );
  }
}
DART

echo "== 3. QRValidationScreen: no iniciar cámara al abrir; modo manual seguro =="
mkdir -p apps/flutter/lib/screens/validation

cat > apps/flutter/lib/screens/validation/qr_validation_screen.dart <<'DART'
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../services/api_client.dart';
import '../../widgets/ubvf_mascot_protocol.dart';

class QrValidationScreen extends StatefulWidget {
  const QrValidationScreen({super.key});

  @override
  State<QrValidationScreen> createState() => _QrValidationScreenState();
}

class _QrValidationScreenState extends State<QrValidationScreen> {
  final _api = ApiClient().dio;
  final _manualCtrl = TextEditingController();

  MobileScannerController? _scanner;
  bool _cameraActiva = false;
  bool _procesando = false;

  String? _payload;
  Map<String, dynamic>? _preview;
  String? _mensaje;
  String? _error;

  @override
  void dispose() {
    _manualCtrl.dispose();
    _scanner?.dispose();
    super.dispose();
  }

  Future<void> _activarCamara() async {
    setState(() {
      _cameraActiva = true;
      _error = null;
      _mensaje = 'Activando cámara...';
    });

    _scanner ??= MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );

    try {
      await _scanner!.start();
      if (!mounted) return;
      setState(() => _mensaje = null);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraActiva = false;
        _error = 'No se pudo activar la cámara. En iOS Simulator usa validación manual o prueba en un iPhone físico.';
      });
    }
  }

  Future<void> _detenerCamara() async {
    try {
      await _scanner?.stop();
    } catch (_) {}

    if (!mounted) return;
    setState(() => _cameraActiva = false);
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_procesando) return;

    final codes = capture.barcodes;
    if (codes.isEmpty) return;

    final value = codes.first.rawValue;
    if (value == null || value.trim().isEmpty) return;

    await _detenerCamara();
    await _previewQr(value.trim());
  }

  Future<void> _previewQr(String value) async {
    setState(() {
      _payload = value;
      _procesando = true;
      _mensaje = 'Validando protocolo UBVF...';
      _error = null;
      _preview = null;
    });

    try {
      final response = await _api.post('/redemption/validar-qr/preview', data: {
        'qr_payload': value,
      });

      if (!mounted) return;

      setState(() {
        _preview = Map<String, dynamic>.from(response.data);
        _mensaje = response.data['message']?.toString() ?? 'Canje validado.';
        _error = null;
      });
    } on DioException catch (e) {
      if (!mounted) return;

      setState(() {
        _preview = null;
        _error = e.response?.data?['message']?.toString() ??
            (e.response?.statusCode == 401
                ? 'Sesión expirada. Vuelve a iniciar sesión.'
                : 'No se pudo validar el QR.');
        _mensaje = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _preview = null;
        _error = 'No se pudo validar el QR.';
        _mensaje = null;
      });
    } finally {
      if (mounted) {
        setState(() => _procesando = false);
      }
    }
  }

  Future<void> _validarManual() async {
    final value = _manualCtrl.text.trim();
    if (value.isEmpty) {
      setState(() => _error = 'Pega o escribe el código QR para validar.');
      return;
    }

    await _detenerCamara();
    await _previewQr(value);
  }

  Future<void> _entregarPremio() async {
    final payload = _payload;
    if (payload == null || payload.isEmpty) return;

    setState(() {
      _procesando = true;
      _error = null;
      _mensaje = 'Entregando premio...';
    });

    try {
      final response = await _api.post('/redemption/validar-qr/consume', data: {
        'qr_payload': payload,
        'observacion': 'Entregado desde app móvil operador',
      });

      if (!mounted) return;

      final data = Map<String, dynamic>.from(response.data);
      final canje = Map<String, dynamic>.from(data['canje'] ?? {});
      final codigo = data['codigo']?.toString() ??
          canje['codigo']?.toString() ??
          _extraerCodigoVisible(payload);

      setState(() {
        _preview = data;
        _mensaje = data['message']?.toString() ?? 'Premio entregado correctamente.';
        _error = null;
      });

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => UbvfMascotProtocolDialog(
          codigo: codigo,
          qrPayload: payload,
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.response?.data?['message']?.toString() ??
            (e.response?.statusCode == 409
                ? 'Este premio ya fue entregado.'
                : 'No se pudo entregar el premio.');
        _mensaje = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'No se pudo entregar el premio.';
        _mensaje = null;
      });
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _nuevoEscaneo() async {
    setState(() {
      _payload = null;
      _preview = null;
      _mensaje = null;
      _error = null;
      _manualCtrl.clear();
    });
  }

  String _extraerCodigoVisible(String payload) {
    if (payload.length <= 30) return payload;
    return '${payload.substring(0, 14)}...${payload.substring(payload.length - 8)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final puedeEntregar = _preview?['puede_entregar'] == true;

    return Column(
      children: [
        Expanded(
          flex: 5,
          child: _cameraActiva && _scanner != null
              ? Stack(
                  children: [
                    MobileScanner(
                      controller: _scanner!,
                      onDetect: _onDetect,
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Center(
                          child: Container(
                            width: 240,
                            height: 240,
                            decoration: BoxDecoration(
                              border: Border.all(color: c.primary, width: 4),
                              borderRadius: BorderRadius.circular(26),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: FilledButton.icon(
                        onPressed: _detenerCamara,
                        icon: const Icon(Icons.close),
                        label: const Text('Cerrar cámara'),
                      ),
                    ),
                  ],
                )
              : Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  color: c.primary.withOpacity(.06),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.qr_code_scanner_rounded, size: 72, color: c.primary),
                      const SizedBox(height: 12),
                      Text(
                        'Validación de QR',
                        style: TextStyle(
                          color: c.primary,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'En iOS Simulator usa modo manual. En iPhone físico puedes activar la cámara.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.onSurface.withOpacity(.65)),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _procesando ? null : _activarCamara,
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Activar cámara'),
                      ),
                    ],
                  ),
                ),
        ),

        Expanded(
          flex: 6,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _manualCtrl,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Código QR manual',
                    hintText: 'Pega aquí el payload del QR si estás en simulador',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _procesando ? null : _validarManual,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Validar manualmente'),
                ),

                if (_procesando) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                ],

                if (_mensaje != null) ...[
                  const SizedBox(height: 12),
                  _statusBox(
                    icon: Icons.verified_user_outlined,
                    color: c.primary,
                    title: _mensaje!,
                  ),
                ],

                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _statusBox(
                    icon: Icons.error_outline,
                    color: c.error,
                    title: _error!,
                  ),
                ],

                if (_preview != null) ...[
                  const SizedBox(height: 14),
                  _infoCard(_preview!),
                ],

                const SizedBox(height: 16),

                if (puedeEntregar)
                  FilledButton.icon(
                    onPressed: _procesando ? null : _entregarPremio,
                    icon: const Icon(Icons.card_giftcard_rounded),
                    label: const Text('Entregar premio'),
                  ),

                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _procesando ? null : _nuevoEscaneo,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Nueva validación'),
                ),

                if (_payload != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Código leído: ${_extraerCodigoVisible(_payload!)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: c.onSurface.withOpacity(.55)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusBox({
    required IconData icon,
    required Color color,
    required String title,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(.16)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(Map<String, dynamic> data) {
    final beneficio = Map<String, dynamic>.from(data['beneficio'] ?? {});
    final alumno = Map<String, dynamic>.from(data['alumno'] ?? {});
    final canje = Map<String, dynamic>.from(data['canje'] ?? {});
    final c = Theme.of(context).colorScheme;

    final alumnoNombre = [
      alumno['nombres'],
      alumno['apellidos'],
    ].where((x) => x != null && x.toString().trim().isNotEmpty).join(' ');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Premio', style: TextStyle(color: c.primary, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(
              beneficio['nombre']?.toString() ?? 'Beneficio no identificado',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            if (beneficio['descripcion'] != null) ...[
              const SizedBox(height: 4),
              Text(
                beneficio['descripcion'].toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const Divider(height: 24),
            _row('Alumno', alumnoNombre.isEmpty ? alumno['username']?.toString() ?? 'No identificado' : alumnoNombre),
            _row('Código', canje['codigo']?.toString() ?? data['codigo']?.toString() ?? '-'),
            _row('Estado', data['estado']?.toString() ?? '-'),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 86,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
DART

echo "== 4. Limpieza Flutter/iOS =="
cd apps/flutter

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
echo "Backup: $BACKUP_DIR"
echo ""
echo "Ejecuta:"
echo "cd apps/flutter"
echo "flutter run -d 1FF988E4-79C4-4DF0-9E5A-233E8B039DFA --dart-define=API_BASE_URL=http://localhost:39080"
