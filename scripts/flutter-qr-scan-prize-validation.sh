#!/usr/bin/env bash
set -euo pipefail

echo "== QR Scanner: validar y entregar premio =="

if [ ! -d apps/flutter/lib ] || [ ! -d apps/laravel ]; then
  echo "ERROR: ejecuta desde la raíz de upeu-fidelidad."
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="backups/qr_validation_${STAMP}"
mkdir -p "$BACKUP_DIR"

backup() {
  local f="$1"
  if [ -f "$f" ]; then
    mkdir -p "$BACKUP_DIR/$(dirname "$f")"
    cp "$f" "$BACKUP_DIR/$f"
  fi
}

backup apps/laravel/routes/api.php
backup apps/flutter/pubspec.yaml
backup apps/flutter/ios/Runner/Info.plist
backup apps/flutter/lib/screens/home_shell.dart

echo "== 1. Tabla de auditoría QR =="
docker compose exec -T postgres psql -U "${POSTGRES_USER:-fidelidad_user}" -d "${POSTGRES_DB:-upeu_fidelidad}" <<'SQL'
CREATE TABLE IF NOT EXISTS qr_validation_audits (
    id BIGSERIAL PRIMARY KEY,
    codigo VARCHAR(255) NOT NULL,
    tabla_canje VARCHAR(120) NULL,
    canje_id BIGINT NULL,
    beneficio_id BIGINT NULL,
    usuario_id BIGINT NULL,
    operador_id BIGINT NULL,
    accion VARCHAR(40) NOT NULL,
    estado_resultado VARCHAR(40) NOT NULL,
    mensaje TEXT NULL,
    payload JSONB NULL,
    ip VARCHAR(80) NULL,
    user_agent TEXT NULL,
    created_at TIMESTAMP NULL DEFAULT NOW(),
    updated_at TIMESTAMP NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS qr_validation_audits_codigo_idx ON qr_validation_audits(codigo);
CREATE INDEX IF NOT EXISTS qr_validation_audits_canje_idx ON qr_validation_audits(tabla_canje, canje_id);
CREATE INDEX IF NOT EXISTS qr_validation_audits_accion_idx ON qr_validation_audits(accion);
SQL

echo "== 2. Controlador backend para preview + consumo =="
mkdir -p apps/laravel/app/Http/Controllers/Api/Redemption

cat > apps/laravel/app/Http/Controllers/Api/Redemption/QrPrizeValidationController.php <<'PHP'
<?php

namespace App\Http\Controllers\Api\Redemption;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

class QrPrizeValidationController extends Controller
{
    public function preview(Request $request)
    {
        $request->validate([
            'qr_payload' => 'required|string|max:4000',
        ]);

        $codigo = $this->extraerCodigo($request->input('qr_payload'));
        $canje = $this->buscarCanje($codigo);

        if (! $canje) {
            $this->auditar($request, $codigo, 'preview', 'no_encontrado', 'El código no existe o no pertenece a un canje.');
            return response()->json([
                'message' => 'Código no encontrado.',
                'codigo' => $codigo,
                'puede_entregar' => false,
            ], 404);
        }

        $estado = $this->estadoCanje($canje);
        $yaConsumido = $this->estaConsumido($estado);

        $this->auditar(
            $request,
            $codigo,
            'preview',
            $yaConsumido ? 'ya_consumido' : 'valido',
            $yaConsumido ? 'El canje ya fue consumido.' : 'Canje válido para entrega.',
            $canje
        );

        return response()->json([
            'message' => $yaConsumido ? 'Este canje ya fue usado.' : 'Canje válido.',
            'puede_entregar' => ! $yaConsumido,
            'codigo' => $codigo,
            'estado' => $estado,
            'canje' => [
                'id' => $canje['id'],
                'tabla' => $canje['tabla'],
                'beneficio_id' => $canje['beneficio_id'],
                'usuario_id' => $canje['usuario_id'],
                'codigo' => $canje['codigo'],
                'creado_en' => $canje['created_at'] ?? null,
                'consumido_en' => $canje['consumido_en'] ?? null,
            ],
            'beneficio' => $this->beneficio($canje['beneficio_id']),
            'alumno' => $this->usuario($canje['usuario_id']),
        ]);
    }

    public function consume(Request $request)
    {
        $request->validate([
            'qr_payload' => 'required|string|max:4000',
            'observacion' => 'nullable|string|max:500',
        ]);

        $codigo = $this->extraerCodigo($request->input('qr_payload'));

        return DB::transaction(function () use ($request, $codigo) {
            $canje = $this->buscarCanje($codigo, true);

            if (! $canje) {
                $this->auditar($request, $codigo, 'consume', 'no_encontrado', 'Intento de consumo con código inexistente.');
                return response()->json([
                    'message' => 'Código no encontrado.',
                    'puede_entregar' => false,
                ], 404);
            }

            $estado = $this->estadoCanje($canje);

            if ($this->estaConsumido($estado)) {
                $this->auditar($request, $codigo, 'consume', 'ya_consumido', 'El canje ya había sido consumido.', $canje);

                return response()->json([
                    'message' => 'Este premio ya fue entregado anteriormente.',
                    'puede_entregar' => false,
                    'estado' => $estado,
                    'canje' => [
                        'id' => $canje['id'],
                        'tabla' => $canje['tabla'],
                        'codigo' => $canje['codigo'],
                    ],
                    'beneficio' => $this->beneficio($canje['beneficio_id']),
                    'alumno' => $this->usuario($canje['usuario_id']),
                ], 409);
            }

            $this->marcarCanjeConsumido($canje, $request);
            $this->marcarVoucherConsumido($canje);

            $canjeActualizado = $this->buscarCanje($codigo, false);

            $this->auditar($request, $codigo, 'consume', 'entregado', 'Premio entregado correctamente.', $canjeActualizado ?: $canje);

            return response()->json([
                'message' => 'Premio entregado correctamente.',
                'puede_entregar' => false,
                'estado' => 'consumido',
                'codigo' => $codigo,
                'canje' => [
                    'id' => $canje['id'],
                    'tabla' => $canje['tabla'],
                    'codigo' => $canje['codigo'],
                    'consumido_en' => now()->toDateTimeString(),
                ],
                'beneficio' => $this->beneficio($canje['beneficio_id']),
                'alumno' => $this->usuario($canje['usuario_id']),
            ]);
        });
    }

    private function extraerCodigo(string $payload): string
    {
        $payload = trim($payload);

        $json = json_decode($payload, true);
        if (is_array($json)) {
            foreach (['codigo_canje', 'codigo', 'code', 'redemption_code', 'voucher_code'] as $key) {
                if (! empty($json[$key])) {
                    return trim((string) $json[$key]);
                }
            }

            if (! empty($json['qr_payload'])) {
                return $this->extraerCodigo((string) $json['qr_payload']);
            }
        }

        if (preg_match('/"codigo_canje"\s*:\s*"([^"]+)"/', $payload, $m)) {
            return trim($m[1]);
        }

        if (preg_match('/"codigo"\s*:\s*"([^"]+)"/', $payload, $m)) {
            return trim($m[1]);
        }

        // Soporta payload tipo UBV1:GZ32L:<len>:<base32> o UBVF:<codigo>.
        if (preg_match('/^(UBV1|UBVF|UBVF1)\:/i', $payload)) {
            return $payload;
        }

        return $payload;
    }

    private function buscarCanje(string $codigo, bool $lock = false): ?array
    {
        $tablas = [
            'canjes',
            'redenciones',
            'redemptions',
            'beneficio_canjes',
            'beneficio_redemptions',
            'loy_redemptions',
        ];

        foreach ($tablas as $tabla) {
            if (! Schema::hasTable($tabla)) {
                continue;
            }

            $cols = Schema::getColumnListing($tabla);
            $codigoCols = array_values(array_intersect($cols, [
                'codigo_canje',
                'codigo',
                'qr_payload',
                'codigo_qr',
                'redemption_code',
                'voucher_code',
                'ubvf_payload',
            ]));

            foreach ($codigoCols as $codigoCol) {
                $q = DB::table($tabla)->where($codigoCol, $codigo);

                if ($lock) {
                    $q->lockForUpdate();
                }

                $row = $q->first();

                if ($row) {
                    return $this->normalizarCanje($tabla, (array) $row, $codigoCol);
                }
            }
        }

        // Fallback: buscar por voucher digital.
        foreach (['vouchers_digitales', 'voucher_digitals', 'vouchers'] as $tablaVoucher) {
            if (! Schema::hasTable($tablaVoucher)) {
                continue;
            }

            $cols = Schema::getColumnListing($tablaVoucher);
            if (! in_array('codigo', $cols, true)) {
                continue;
            }

            $voucher = DB::table($tablaVoucher)->where('codigo', $codigo)->first();
            if (! $voucher) {
                continue;
            }

            $voucherArr = (array) $voucher;

            foreach ($tablas as $tablaCanje) {
                if (! Schema::hasTable($tablaCanje)) {
                    continue;
                }

                $canjeCols = Schema::getColumnListing($tablaCanje);
                foreach (['voucher_id', 'voucher_digital_id', 'id_voucher'] as $voucherFk) {
                    if (! in_array($voucherFk, $canjeCols, true)) {
                        continue;
                    }

                    $q = DB::table($tablaCanje)->where($voucherFk, $voucherArr['id']);
                    if ($lock) {
                        $q->lockForUpdate();
                    }

                    $row = $q->first();

                    if ($row) {
                        return $this->normalizarCanje($tablaCanje, (array) $row, $voucherFk, $voucherArr);
                    }
                }
            }
        }

        return null;
    }

    private function normalizarCanje(string $tabla, array $row, string $codigoCol, ?array $voucher = null): array
    {
        $cols = Schema::getColumnListing($tabla);

        $beneficioId = $this->firstValue($row, ['beneficio_id', 'id_beneficio']);
        $usuarioId = $this->firstValue($row, ['usuario_id', 'user_id', 'alumno_id', 'id_usuario']);

        $codigo = $this->firstValue($row, [
            'codigo_canje',
            'codigo',
            'qr_payload',
            'codigo_qr',
            'redemption_code',
            'voucher_code',
            'ubvf_payload',
        ]);

        if (! $codigo && $voucher) {
            $codigo = $voucher['codigo'] ?? null;
        }

        $estado = $this->firstValue($row, ['estado', 'status', 'state']);
        $consumidoEn = $this->firstValue($row, ['consumido_en', 'fecha_consumo', 'redeemed_at', 'used_at', 'delivered_at']);

        return [
            'tabla' => $tabla,
            'raw' => $row,
            'cols' => $cols,
            'id' => $row['id'] ?? null,
            'beneficio_id' => $beneficioId,
            'usuario_id' => $usuarioId,
            'codigo' => $codigo,
            'codigo_col' => $codigoCol,
            'estado' => $estado,
            'consumido_en' => $consumidoEn,
            'voucher' => $voucher,
            'created_at' => $row['created_at'] ?? null,
        ];
    }

    private function firstValue(array $row, array $keys)
    {
        foreach ($keys as $key) {
            if (array_key_exists($key, $row) && $row[$key] !== null && $row[$key] !== '') {
                return $row[$key];
            }
        }

        return null;
    }

    private function estadoCanje(array $canje): string
    {
        $estado = strtolower((string) ($canje['estado'] ?? ''));

        if ($estado === '' && ! empty($canje['consumido_en'])) {
            return 'consumido';
        }

        return $estado ?: 'pendiente';
    }

    private function estaConsumido(string $estado): bool
    {
        return in_array(strtolower($estado), [
            'consumido',
            'usado',
            'used',
            'redeemed',
            'entregado',
            'delivered',
            'expired',
            'vencido',
            'cancelado',
            'cancelled',
        ], true);
    }

    private function marcarCanjeConsumido(array $canje, Request $request): void
    {
        $tabla = $canje['tabla'];
        $cols = $canje['cols'];
        $update = [];

        foreach (['estado', 'status', 'state'] as $col) {
            if (in_array($col, $cols, true)) {
                $update[$col] = 'consumido';
                break;
            }
        }

        foreach (['consumido_en', 'fecha_consumo', 'redeemed_at', 'used_at', 'delivered_at'] as $col) {
            if (in_array($col, $cols, true)) {
                $update[$col] = now();
                break;
            }
        }

        foreach (['operador_id', 'validado_por', 'delivered_by'] as $col) {
            if (in_array($col, $cols, true)) {
                $update[$col] = optional($request->user())->id;
                break;
            }
        }

        foreach (['observacion_consumo', 'observacion', 'delivery_note'] as $col) {
            if (in_array($col, $cols, true)) {
                $update[$col] = $request->input('observacion');
                break;
            }
        }

        if (in_array('updated_at', $cols, true)) {
            $update['updated_at'] = now();
        }

        if ($update) {
            DB::table($tabla)->where('id', $canje['id'])->update($update);
        }
    }

    private function marcarVoucherConsumido(array $canje): void
    {
        $voucher = $canje['voucher'] ?? null;

        if (! $voucher || empty($voucher['id'])) {
            return;
        }

        foreach (['vouchers_digitales', 'voucher_digitals', 'vouchers'] as $tabla) {
            if (! Schema::hasTable($tabla)) {
                continue;
            }

            $cols = Schema::getColumnListing($tabla);
            $update = [];

            foreach (['estado', 'status', 'state'] as $col) {
                if (in_array($col, $cols, true)) {
                    $update[$col] = 'usado';
                    break;
                }
            }

            foreach (['usado_en', 'used_at', 'redeemed_at'] as $col) {
                if (in_array($col, $cols, true)) {
                    $update[$col] = now();
                    break;
                }
            }

            if (in_array('updated_at', $cols, true)) {
                $update['updated_at'] = now();
            }

            if ($update) {
                DB::table($tabla)->where('id', $voucher['id'])->update($update);
            }

            return;
        }
    }

    private function beneficio($id): ?array
    {
        if (! $id || ! Schema::hasTable('beneficios')) {
            return null;
        }

        $row = DB::table('beneficios')->where('id', $id)->first();
        if (! $row) {
            return null;
        }

        $r = (array) $row;

        return [
            'id' => $r['id'] ?? null,
            'nombre' => $r['nombre'] ?? null,
            'descripcion' => $r['descripcion'] ?? null,
            'puntos_requeridos' => $r['puntos_requeridos'] ?? null,
            'tipo' => $r['tipo'] ?? null,
            'modo_canje' => $r['modo_canje'] ?? null,
        ];
    }

    private function usuario($id): ?array
    {
        if (! $id || ! Schema::hasTable('usuarios_fidelidad')) {
            return null;
        }

        $row = DB::table('usuarios_fidelidad')->where('id', $id)->first();
        if (! $row) {
            return null;
        }

        $r = (array) $row;

        return [
            'id' => $r['id'] ?? null,
            'username' => $r['username'] ?? null,
            'email' => $r['email'] ?? null,
            'nombres' => $r['nombres'] ?? null,
            'apellidos' => $r['apellidos'] ?? null,
            'codigo' => $r['codigo'] ?? null,
        ];
    }

    private function auditar(Request $request, string $codigo, string $accion, string $estado, string $mensaje, ?array $canje = null): void
    {
        try {
            if (! Schema::hasTable('qr_validation_audits')) {
                return;
            }

            DB::table('qr_validation_audits')->insert([
                'codigo' => $codigo,
                'tabla_canje' => $canje['tabla'] ?? null,
                'canje_id' => $canje['id'] ?? null,
                'beneficio_id' => $canje['beneficio_id'] ?? null,
                'usuario_id' => $canje['usuario_id'] ?? null,
                'operador_id' => optional($request->user())->id,
                'accion' => $accion,
                'estado_resultado' => $estado,
                'mensaje' => $mensaje,
                'payload' => json_encode([
                    'request' => $request->only(['observacion']),
                    'canje' => $canje ? [
                        'tabla' => $canje['tabla'],
                        'id' => $canje['id'],
                        'estado' => $canje['estado'],
                    ] : null,
                ]),
                'ip' => $request->ip(),
                'user_agent' => substr((string) $request->userAgent(), 0, 1000),
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        } catch (\Throwable $e) {
            // La auditoría no debe romper la operación principal.
        }
    }
}
PHP

echo "== 3. Rutas API QR =="
python3 - <<'PY'
from pathlib import Path
import re

p = Path("apps/laravel/routes/api.php")
txt = p.read_text()

use_line = "use App\\Http\\Controllers\\Api\\Redemption\\QrPrizeValidationController;\n"
if use_line not in txt:
    matches = list(re.finditer(r"^use .+;$", txt, flags=re.M))
    if matches:
        pos = matches[-1].end()
        txt = txt[:pos] + "\n" + use_line + txt[pos:]
    else:
        txt = "<?php\n\n" + use_line + txt.replace("<?php", "", 1)

route_block = """
Route::middleware(['auth:sanctum'])->prefix('redemption/validar-qr')->group(function () {
    Route::post('/preview', [QrPrizeValidationController::class, 'preview']);
    Route::post('/consume', [QrPrizeValidationController::class, 'consume']);
});
"""

if "QrPrizeValidationController::class" not in txt.split("Route::middleware(['auth:sanctum'])->prefix('redemption/validar-qr')")[0] and "redemption/validar-qr" not in txt:
    txt += "\n" + route_block + "\n"
elif "redemption/validar-qr" not in txt:
    txt += "\n" + route_block + "\n"

p.write_text(txt)
PY

echo "== 4. Validando backend =="
docker compose exec -T laravel php -l app/Http/Controllers/Api/Redemption/QrPrizeValidationController.php
docker compose exec -T laravel php artisan route:clear
docker compose exec -T laravel php artisan optimize:clear
docker compose restart laravel proxy

echo "== 5. Agregando mobile_scanner a Flutter =="
cd apps/flutter

if ! grep -q "mobile_scanner:" pubspec.yaml; then
  flutter pub add mobile_scanner
else
  echo "mobile_scanner ya existe."
fi

echo "== 6. Permiso de cámara iOS =="
python3 - <<'PY'
from pathlib import Path

p = Path("ios/Runner/Info.plist")
txt = p.read_text()

if "NSCameraUsageDescription" not in txt:
    txt = txt.replace(
        "</dict>",
        """	<key>NSCameraUsageDescription</key>
	<string>Se usará la cámara para escanear códigos QR de canje y validar premios.</string>
</dict>"""
    )

p.write_text(txt)
PY

echo "== 7. Pantalla Flutter de escaneo QR =="
mkdir -p lib/screens/validation

cat > lib/screens/validation/qr_validation_screen.dart <<'DART'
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
  final _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );

  bool _procesando = false;
  bool _scannerActivo = true;
  String? _payload;
  Map<String, dynamic>? _preview;
  String? _mensaje;
  String? _error;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_procesando || !_scannerActivo) return;

    final codes = capture.barcodes;
    if (codes.isEmpty) return;

    final value = codes.first.rawValue;
    if (value == null || value.trim().isEmpty) return;

    setState(() {
      _payload = value.trim();
      _procesando = true;
      _scannerActivo = false;
      _mensaje = 'Validando protocolo UBVF...';
      _error = null;
      _preview = null;
    });

    await _scanner.stop();
    await _previewQr(value.trim());
  }

  Future<void> _previewQr(String value) async {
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
      _scannerActivo = true;
    });

    await _scanner.start();
  }

  String _extraerCodigoVisible(String payload) {
    if (payload.length <= 28) return payload;
    return '${payload.substring(0, 14)}...${payload.substring(payload.length - 8)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final puedeEntregar = _preview?['puede_entregar'] == true;

    return Scaffold(
      body: Column(
        children: [
          if (_scannerActivo)
            Expanded(
              flex: 5,
              child: Stack(
                children: [
                  MobileScanner(
                    controller: _scanner,
                    onDetect: _onDetect,
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.black.withOpacity(.15), width: 1),
                        ),
                        child: Center(
                          child: Container(
                            width: 240,
                            height: 240,
                            decoration: BoxDecoration(
                              border: Border.all(color: c.primary, width: 4),
                              borderRadius: BorderRadius.circular(26),
                              boxShadow: [
                                BoxShadow(
                                  color: c.primary.withOpacity(.25),
                                  blurRadius: 26,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 18,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(.58),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text(
                        'Apunta al QR del alumno para validar el premio.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                color: c.primary.withOpacity(.06),
                child: Center(
                  child: Icon(Icons.qr_code_scanner_rounded, size: 92, color: c.primary),
                ),
              ),
            ),

          Expanded(
            flex: 5,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Validación de canje',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: c.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Escanea el QR, verifica los datos y confirma la entrega del premio.',
                    style: TextStyle(color: c.onSurface.withOpacity(.62)),
                  ),
                  const SizedBox(height: 16),

                  if (_procesando)
                    const LinearProgressIndicator(),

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

                  const SizedBox(height: 18),

                  if (puedeEntregar)
                    FilledButton.icon(
                      onPressed: _procesando ? null : _entregarPremio,
                      icon: const Icon(Icons.card_giftcard_rounded),
                      label: const Text('Entregar premio'),
                    ),

                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _procesando ? null : _nuevoEscaneo,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: Text(_payload == null ? 'Iniciar escaneo' : 'Escanear otro QR'),
                  ),

                  if (_payload != null) ...[
                    const SizedBox(height: 12),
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

echo "== 8. HomeShell con pestaña Validar QR =="
cat > lib/screens/home_shell.dart <<'DART'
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

  final _pantallas = const [
    WalletScreen(),
    CatalogScreen(),
    MyCouponsScreen(),
    AchievementsScreen(),
    QrValidationScreen(),
    NotificationsScreen(),
  ];

  final _titulos = const [
    'Billetera',
    'Catálogo',
    'Mis cupones',
    'Logros',
    'Validar QR',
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
          BottomNavigationBarItem(icon: Icon(Icons.qr_code_scanner_rounded), label: 'Validar'),
          BottomNavigationBarItem(icon: Icon(Icons.notifications_outlined), label: 'Avisos'),
        ],
      ),
    );
  }
}
DART

echo "== 9. Limpiar backups internos si existen =="
for d in _backups_*; do
  if [ -d "$d" ]; then
    mkdir -p "../../backups/flutter_internal_backups_${STAMP}"
    mv "$d" "../../backups/flutter_internal_backups_${STAMP}/"
  fi
done

echo "== 10. Flutter clean/pub/analyze =="
flutter clean
flutter pub get
flutter analyze || true

echo ""
echo "LISTO."
echo "Backend:"
echo "  POST /api/redemption/validar-qr/preview"
echo "  POST /api/redemption/validar-qr/consume"
echo ""
echo "Flutter:"
echo "  Nueva pestaña inferior: Validar"
echo ""
echo "Backup: $BACKUP_DIR"
