#!/usr/bin/env bash
set -euo pipefail

echo "== Hard reset iOS sin mobile_scanner =="

if [ ! -d apps/flutter ]; then
  echo "ERROR: ejecuta desde la raíz de upeu-fidelidad."
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="backups/hard_reset_ios_no_scanner_${STAMP}"
mkdir -p "$BACKUP_DIR"

cp apps/flutter/pubspec.yaml "$BACKUP_DIR/pubspec.yaml.bak" 2>/dev/null || true
cp apps/flutter/lib/screens/validation/qr_validation_screen.dart "$BACKUP_DIR/qr_validation_screen.dart.bak" 2>/dev/null || true

cd apps/flutter

echo "== 1. Quitando mobile_scanner del código y dependencias =="
python3 - <<'PY'
from pathlib import Path

p = Path("pubspec.yaml")
txt = p.read_text()
lines = []
for line in txt.splitlines():
    if "mobile_scanner:" in line:
        continue
    lines.append(line)
p.write_text("\n".join(lines) + "\n")
PY

flutter pub get

echo "== 2. Pantalla QR manual sin import nativo =="
mkdir -p lib/screens/validation

cat > lib/screens/validation/qr_validation_screen.dart <<'DART'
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
  final _ctrl = TextEditingController();

  bool _procesando = false;
  String? _payload;
  Map<String, dynamic>? _preview;
  String? _mensaje;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _validar() async {
    final value = _ctrl.text.trim();

    if (value.isEmpty) {
      setState(() {
        _error = 'Pega el código o payload QR del alumno.';
        _mensaje = null;
      });
      return;
    }

    setState(() {
      _procesando = true;
      _payload = value;
      _preview = null;
      _mensaje = 'Validando protocolo UBVF...';
      _error = null;
    });

    try {
      final res = await _api.post('/redemption/validar-qr/preview', data: {
        'qr_payload': value,
      });

      if (!mounted) return;

      setState(() {
        _preview = Map<String, dynamic>.from(res.data);
        _mensaje = res.data['message']?.toString() ?? 'Canje válido.';
        _error = null;
      });
    } on DioException catch (e) {
      if (!mounted) return;

      setState(() {
        _preview = null;
        _mensaje = null;
        _error = e.response?.data?['message']?.toString() ??
            (e.response?.statusCode == 401
                ? 'Sesión expirada. Cierra sesión e ingresa nuevamente.'
                : 'No se pudo validar el código.');
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _preview = null;
        _mensaje = null;
        _error = 'No se pudo validar el código.';
      });
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _entregar() async {
    final payload = _payload;

    if (payload == null || payload.isEmpty) {
      setState(() => _error = 'Primero valida un código.');
      return;
    }

    setState(() {
      _procesando = true;
      _mensaje = 'Entregando premio...';
      _error = null;
    });

    try {
      final res = await _api.post('/redemption/validar-qr/consume', data: {
        'qr_payload': payload,
        'observacion': 'Entregado desde app móvil operador',
      });

      if (!mounted) return;

      final data = Map<String, dynamic>.from(res.data);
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
        _mensaje = null;
        _error = e.response?.data?['message']?.toString() ??
            (e.response?.statusCode == 409
                ? 'Este premio ya fue entregado anteriormente.'
                : 'No se pudo entregar el premio.');
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _mensaje = null;
        _error = 'No se pudo entregar el premio.';
      });
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  void _limpiar() {
    setState(() {
      _ctrl.clear();
      _payload = null;
      _preview = null;
      _mensaje = null;
      _error = null;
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
                    Icon(Icons.qr_code_2_rounded, size: 72, color: c.primary),
                    const SizedBox(height: 12),
                    Text(
                      'Validar QR de canje',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Modo manual estable para iOS Simulator. Pega aquí el contenido del QR del alumno.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.onSurface.withOpacity(.62)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Código QR del alumno',
                hintText: 'UBV1..., UBVF... o código de canje',
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _procesando ? null : _validar,
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Validar código'),
            ),
            if (_procesando) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
            if (_mensaje != null) ...[
              const SizedBox(height: 14),
              _statusBox(Icons.verified_user_outlined, c.primary, _mensaje!),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              _statusBox(Icons.error_outline, c.error, _error!),
            ],
            if (_preview != null) ...[
              const SizedBox(height: 14),
              _infoCard(_preview!),
            ],
            const SizedBox(height: 18),
            if (puedeEntregar)
              FilledButton.icon(
                onPressed: _procesando ? null : _entregar,
                icon: const Icon(Icons.card_giftcard_rounded),
                label: const Text('Entregar premio'),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _procesando ? null : _limpiar,
              icon: const Icon(Icons.refresh),
              label: const Text('Nueva validación'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBox(IconData icon, Color color, String text) {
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
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(Map<String, dynamic> data) {
    final c = Theme.of(context).colorScheme;
    final beneficio = Map<String, dynamic>.from(data['beneficio'] ?? {});
    final alumno = Map<String, dynamic>.from(data['alumno'] ?? {});
    final canje = Map<String, dynamic>.from(data['canje'] ?? {});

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
          SizedBox(width: 86, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
DART

echo "== 3. Verificando que no queden referencias a mobile_scanner =="
grep -R "mobile_scanner" -n \
  pubspec.yaml pubspec.lock .flutter-plugins .flutter-plugins-dependencies lib ios 2>/dev/null || true

echo "== 4. Limpieza profunda iOS =="
flutter clean
rm -rf build
rm -rf .dart_tool
rm -rf ios/Pods
rm -f ios/Podfile.lock
rm -rf ~/Library/Developer/Xcode/DerivedData/Runner-* || true

echo "== 5. Desinstalando app anterior del simulador =="
xcrun simctl shutdown 1FF988E4-79C4-4DF0-9E5A-233E8B039DFA || true
xcrun simctl boot 1FF988E4-79C4-4DF0-9E5A-233E8B039DFA || true
xcrun simctl uninstall 1FF988E4-79C4-4DF0-9E5A-233E8B039DFA com.example.upeuFidelidad || true

echo "== 6. Reinstalando dependencias =="
flutter pub get

cd ios
COCOAPODS_DISABLE_STATS=true pod install --verbose
cd ..

echo "== 7. Confirmación final: mobile_scanner NO debe aparecer =="
if grep -R "mobile_scanner" -n pubspec.yaml pubspec.lock .flutter-plugins-dependencies ios/Podfile.lock ios/Pods 2>/dev/null; then
  echo "ERROR: mobile_scanner todavía aparece. No ejecutes aún."
  exit 1
else
  echo "OK: mobile_scanner eliminado."
fi

flutter analyze || true

echo ""
echo "LISTO."
echo "Ahora corre:"
echo "flutter run -d 1FF988E4-79C4-4DF0-9E5A-233E8B039DFA --dart-define=API_BASE_URL=http://localhost:39080"
