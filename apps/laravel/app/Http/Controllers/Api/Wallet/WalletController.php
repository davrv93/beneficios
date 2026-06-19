<?php

namespace App\Http\Controllers\Api\Wallet;

use App\Http\Controllers\Controller;
use App\Models\Beneficio;
use App\Models\BilleteraPuntos;
use App\Models\TransaccionPuntos;
use App\Services\NivelService;
use Illuminate\Http\Request;

class WalletController extends Controller
{
    public function __construct(protected NivelService $niveles)
    {
    }

    /**
     * GET /api/wallet
     * Saldo en tiempo real + puntos próximos a vencer + nivel actual.
     */
    public function index(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');

        $billetera = BilleteraPuntos::firstOrCreate(['usuario_id' => $usuario->id]);
        $proximosAVencer = $billetera->proximosAVencer(30);
        $progresoNivel = $this->niveles->progresoSiguienteNivel($usuario);

        return response()->json([
            'saldo_actual' => $billetera->saldo_actual,
            'puntos_acumulados_total' => $billetera->puntos_acumulados_total,
            'puntos_canjeados_total' => $billetera->puntos_canjeados_total,
            'puntos_expirados_total' => $billetera->puntos_expirados_total,
            'proximos_a_vencer' => $proximosAVencer->map(fn ($lote) => [
                'puntos' => $lote->puntos_restantes,
                'fecha_expiracion' => $lote->fecha_expiracion->toDateString(),
                'dias_restantes' => now()->diffInDays($lote->fecha_expiracion, false),
            ]),
            'nivel' => $progresoNivel,
            'recompensas_universidad' => Beneficio::where('activo', true)
                ->where('es_recompensa_universidad', true)
                ->where('puntos_requeridos', '<=', max(0, (int) $billetera->saldo_actual))
                ->with(['categoria', 'marca'])
                ->orderBy('puntos_requeridos')
                ->limit(6)
                ->get(),
            'arquitectura_puntos' => [
                'expiracion_modo' => config('fidelidad.puntos_expiracion_modo', 'semestre'),
                'mensaje' => 'Los puntos tienen caducidad semestral para evitar inflación y generar urgencia de uso.',
            ],
        ]);
    }

    public function recompensasUniversidad(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');
        $billetera = BilleteraPuntos::firstOrCreate(['usuario_id' => $usuario->id]);

        return response()->json([
            'saldo_actual' => $billetera->saldo_actual,
            'items' => Beneficio::where('activo', true)
                ->where('es_recompensa_universidad', true)
                ->with(['categoria', 'marca'])
                ->orderBy('puntos_requeridos')
                ->get()
                ->map(function ($beneficio) use ($billetera) {
                    $beneficio->puede_canjear = $billetera->saldo_actual >= $beneficio->puntos_requeridos;
                    return $beneficio;
                }),
        ]);
    }

    /**
     * GET /api/wallet/transacciones
     * Historial paginado: acumulación vs canje vs expiración.
     */
    public function transacciones(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');

        $query = TransaccionPuntos::where('usuario_id', $usuario->id)
            ->with(['canje.beneficio', 'reglaAcumulacion'])
            ->orderByDesc('created_at');

        if ($tipo = $request->query('tipo')) {
            $query->where('tipo', $tipo);
        }

        $transacciones = $query->paginate((int) $request->input('per_page', 20));

        return response()->json($transacciones);
    }

    /**
     * GET /api/wallet/proximos-a-vencer?dias=30
     */
    public function proximosAVencer(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');
        $dias = (int) $request->input('dias', 30);

        $billetera = BilleteraPuntos::firstOrCreate(['usuario_id' => $usuario->id]);

        return response()->json([
            'dias_umbral' => $dias,
            'lotes' => $billetera->proximosAVencer($dias)->map(fn ($lote) => [
                'id' => $lote->id,
                'puntos' => $lote->puntos_restantes,
                'fecha_expiracion' => $lote->fecha_expiracion->toDateString(),
                'descripcion' => $lote->descripcion,
            ]),
        ]);
    }
}
