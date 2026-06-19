<?php

namespace App\Http\Controllers\Api\Integration;

use App\Http\Controllers\Controller;
use App\Models\TransaccionPos;
use App\Models\UsuarioFidelidad;
use App\Services\FraudeService;
use App\Services\MisionService;
use App\Services\NivelService;
use App\Services\PuntosService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * Webhook de sincronización con sistemas externos (POS/ERP/CRM de la
 * universidad o de marcas partner). Autenticado por API key estática
 * (ver routes/api.php, middleware 'pos.apikey') ya que es server-to-server,
 * no un usuario final con token OAuth de Django.
 */
class PosSyncController extends Controller
{
    public function __construct(
        protected PuntosService $puntos,
        protected NivelService $niveles,
        protected MisionService $misiones,
        protected FraudeService $fraude,
    ) {
    }

    /**
     * POST /api/integration/pos/transaccion
     * body: { usuario_codigo_upeu, sistema_origen, referencia_externa,
     *         monto, moneda?, categoria_id?, marca_id?, tienda_fisica_id? }
     *
     * Idempotente vía referencia_externa única: reintentos del POS no
     * duplican puntos.
     */
    public function recibirTransaccion(Request $request)
    {
        $request->validate([
            'usuario_codigo_upeu' => 'required|string',
            'sistema_origen' => 'required|string',
            'referencia_externa' => 'required|string',
            'monto' => 'required|numeric|min:0',
            'moneda' => 'nullable|string|size:3',
            'categoria_id' => 'nullable|integer|exists:categorias_beneficio,id',
            'marca_id' => 'nullable|integer|exists:marcas,id',
            'tienda_fisica_id' => 'nullable|integer|exists:tiendas_fisicas,id',
        ]);

        $existente = TransaccionPos::where('referencia_externa', $request->input('referencia_externa'))->first();
        if ($existente) {
            return response()->json([
                'message' => 'Transacción ya procesada previamente (idempotente).',
                'transaccion' => $existente,
            ], 200);
        }

        $usuario = UsuarioFidelidad::where('codigo_upeu', $request->input('usuario_codigo_upeu'))->first();

        $transaccionPos = TransaccionPos::create([
            'usuario_codigo_upeu' => $request->input('usuario_codigo_upeu'),
            'usuario_id' => $usuario?->id,
            'sistema_origen' => $request->input('sistema_origen'),
            'referencia_externa' => $request->input('referencia_externa'),
            'monto' => $request->input('monto'),
            'moneda' => $request->input('moneda', 'PEN'),
            'categoria_id' => $request->input('categoria_id'),
            'marca_id' => $request->input('marca_id'),
            'tienda_fisica_id' => $request->input('tienda_fisica_id'),
            'payload_original' => $request->all(),
        ]);

        if (! $usuario) {
            $transaccionPos->update(['estado' => TransaccionPos::ESTADO_RECHAZADO]);
            return response()->json([
                'message' => 'Usuario no encontrado en el programa de fidelidad. Transacción registrada pero no procesada.',
                'transaccion' => $transaccionPos,
            ], 202);
        }

        $resultado = DB::transaction(function () use ($usuario, $transaccionPos, $request) {
            $movimiento = $this->puntos->acumularPorCompra(
                usuario: $usuario,
                monto: (float) $request->input('monto'),
                categoriaId: $request->input('categoria_id'),
                marcaId: $request->input('marca_id'),
                referenciaExterna: $request->input('referencia_externa'),
            );

            $transaccionPos->update([
                'estado' => TransaccionPos::ESTADO_PROCESADO,
                'puntos_otorgados' => $movimiento->puntos,
                'procesado_en' => now(),
            ]);

            return $movimiento;
        });

        // Post-procesamiento: gamificación, misiones y antifraude (no crítico, no revierte la transacción si falla)
        try {
            $this->niveles->registrarPuntosGanados($usuario, $resultado->puntos);
            $this->misiones->registrarEvento($usuario, 'compras_count');
            $this->misiones->registrarEvento($usuario, 'puntos_acumulados', $request->input('categoria_id'));
            $this->fraude->evaluarAcumulacionMasiva($usuario);
        } catch (\Throwable $e) {
            report($e);
        }

        return response()->json([
            'message' => 'Transacción procesada y puntos acreditados.',
            'puntos_otorgados' => $resultado->puntos,
            'transaccion' => $transaccionPos->fresh(),
        ], 201);
    }
}
