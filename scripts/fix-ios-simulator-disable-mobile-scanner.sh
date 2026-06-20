#!/usr/bin/env bash
set -euo pipefail

echo "== Fix iOS Simulator crash: Validar QR manual sin mobile_scanner =="

if [ ! -d apps/flutter/lib ]; then
  echo "ERROR: ejecuta desde la raíz de upeu-fidelidad."
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="backups/flutter_disable_mobile_scanner_${STAMP}"
mkdir -p "$BACKUP_DIR"

backup() {
  local f="$1"
  if [ -f "$f" ]; then
    mkdir -p "$BACKUP_DIR/$(dirname "$f")"
    cp "$f" "$BACKUP_DIR/$f"
  fi
}

backup apps/flutter/pubspec.yaml
backup apps/flutter/lib/screens/validation/qr_validation_screen.dart
backup apps/flutter/lib/screens/home_shell.dart
backup apps/flutter/ios/Runner/Info.plist

echo "== 1. Reemplazando pantalla Validar por versión estable manual =="
mkdir -p apps/flutter/lib/screens/validation

cat > apps/flutter/lib/screens/validation/qr_validation_screen.dart <<'DART'
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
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

  bool _procesando = false;
  String? _payload;
  Map<String, dynamic>? _preview;
  String? _mensaje;
  String? _error;

  @override
  void dispose() {
    _manualCtrl.dispose();
    super.dispose();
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
                ? 'Sesión expirada. Cierra sesión e ingresa nuevamente.'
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
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _validarManual() async {
    final value = _manualCtrl.text.trim();

    if (value.isEmpty) {
      setState(() => _error = 'Pega el contenido del QR del alumno.');
      return;
    }

    await _previewQr(value);
  }

  Future<void> _entregarPremio() async {
    final payload = _payload;

    if (payload == null || payload.isEmpty) {
      setState(() => _error = 'Primero valida un QR.');
      return;
    }

    setState(() {
      _procesando = true;
      _mensaje = 'Entregando premio...';
      _error = null;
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
          _codigoCorto(payload);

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
                ? 'Este premio ya fue entregado anteriormente.'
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

  void _limpiar() {
    setState(() {
      _payload = null;
      _preview = null;
      _mensaje = null;
      _error = null;
      _manualCtrl.clear();
    });
  }

  String _codigoCorto(String value) {
    if (value.length <= 32) return value;
    return '${value.substring(0, 14)}...${value.substring(value.length - 10)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final puedeEntregar = _preview?['puede_entregar'] == true;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Icon(Icons.qr_code_2_rounded, size: 74, color: c.primary),
                    const SizedBox(height: 12),
                    Text(
                      'Validar QR de canje',
                      style: TextStyle(
                        color: c.primary,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Modo estable para iOS Simulator. Pega el payload/código que contiene el QR del alumno. En iPhone físico se puede activar cámara nativa luego.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.onSurface.withOpacity(.62)),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: _manualCtrl,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Código QR del alumno',
                hintText: 'Ej. UBV1:GZ32L:... o código de canje',
              ),
            ),

            const SizedBox(height: 10),

            FilledButton.icon(
              onPressed: _procesando ? null : _validarManual,
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Validar código'),
            ),

            if (_procesando) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],

            if (_mensaje != null) ...[
              const SizedBox(height: 14),
              _statusBox(
                icon: Icons.verified_user_outlined,
                color: c.primary,
                title: _mensaje!,
              ),
            ],

            if (_error != null) ...[
              const SizedBox(height: 14),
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

            const SizedBox(height: 18),

            if (puedeEntregar)
              FilledButton.icon(
                onPressed: _procesando ? null : _entregarPremio,
                icon: const Icon(Icons.card_giftcard_rounded),
                label: const Text('Entregar premio'),
              ),

            const SizedBox(height: 8),

            OutlinedButton.icon(
              onPressed: _procesando ? null : _limpiar,
              icon: const Icon(Icons.refresh),
              label: const Text('Nueva validación'),
            ),

            if (_payload != null) ...[
              const SizedBox(height: 12),
              Text(
                'Código leído: ${_codigoCorto(_payload!)}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: c.onSurface.withOpacity(.55)),
              ),
            ],
          ],
        ),
      ),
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

echo "== 2. Quitando mobile_scanner del pubspec para evitar carga nativa en simulador =="
cd apps/flutter

dart pub remove mobile_scanner || true

echo "== 3. Limpiando Pods/DerivedData/build =="
flutter clean
rm -rf ios/Pods ios/Podfile.lock build
rm -rf ~/Library/Developer/Xcode/DerivedData/Runner-* || true

flutter pub get

cd ios
COCOAPODS_DISABLE_STATS=true pod install --verbose
cd ..

echo "== 4. Analizando Flutter =="
flutter analyze || true

echo ""
echo "LISTO."
echo "Backup: ../../$BACKUP_DIR"
echo ""
echo "Ejecuta:"
echo "flutter run -d 1FF988E4-79C4-4DF0-9E5A-233E8B039DFA --dart-define=API_BASE_URL=http://localhost:39080"
