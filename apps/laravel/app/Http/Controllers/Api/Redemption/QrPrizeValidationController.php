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
