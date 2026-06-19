<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\AlertaFraude;
use App\Models\Beneficio;
use App\Models\Canje;
use App\Models\TransaccionPuntos;
use App\Models\UsuarioFidelidad;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * Métricas clave del programa de fidelidad para el panel admin:
 * tasa de redención, usuarios activos, breakage (puntos emitidos
 * vs canjeados/expirados), y beneficios más populares.
 *
 * Las consultas pesadas se cachean brevemente en Redis (60s) ya que
 * el dashboard se refresca en vivo vía polling/sockets pero no
 * necesita recalcular en cada request.
 */
class DashboardController extends Controller
{
    public function resumen(Request $request)
    {
        $desde = $request->query('desde', now()->subDays(30)->toDateString());
        $hasta = $request->query('hasta', now()->toDateString());

        $cacheKey = "admin:dashboard:resumen:{$desde}:{$hasta}";

        $data = \Illuminate\Support\Facades\Cache::remember($cacheKey, 60, function () use ($desde, $hasta) {
            return [
                'usuarios_activos' => $this->usuariosActivos($desde, $hasta),
                'tasa_redencion' => $this->tasaRedencion($desde, $hasta),
                'breakage' => $this->breakage(),
                'puntos_emitidos_periodo' => $this->puntosEmitidos($desde, $hasta),
                'puntos_canjeados_periodo' => $this->puntosCanjeados($desde, $hasta),
                'canjes_periodo' => Canje::whereBetween('created_at', [$desde, $hasta . ' 23:59:59'])->count(),
                'alertas_fraude_abiertas' => AlertaFraude::where('estado', AlertaFraude::ESTADO_ABIERTA)->count(),
            ];
        });

        return response()->json($data);
    }

    public function beneficiosPopulares(Request $request)
    {
        $limite = (int) $request->input('limite', 10);

        $populares = Canje::select('beneficio_id', DB::raw('count(*) as total_canjes'), DB::raw('sum(puntos_utilizados) as puntos_totales'))
            ->with('beneficio:id,nombre,categoria_id,marca_id')
            ->groupBy('beneficio_id')
            ->orderByDesc('total_canjes')
            ->limit($limite)
            ->get();

        return response()->json($populares);
    }

    public function costoFinancieroPuntos(Request $request)
    {
        $valorPuntoSoles = (float) $request->query('valor_punto', 0.05);

        $emitidos = TransaccionPuntos::where('tipo', TransaccionPuntos::TIPO_ACUMULACION)->sum('puntos');
        $canjeados = abs((int) TransaccionPuntos::where('tipo', TransaccionPuntos::TIPO_CANJE)->sum('puntos'));
        $expirados = abs((int) TransaccionPuntos::where('tipo', TransaccionPuntos::TIPO_EXPIRACION)->sum('puntos'));
        $pasivoVigente = max(0, $emitidos - $canjeados - $expirados);

        return response()->json([
            'puntos_emitidos_historico' => $emitidos,
            'puntos_canjeados_historico' => $canjeados,
            'puntos_expirados_historico' => $expirados,
            'pasivo_puntos_vigentes' => $pasivoVigente,
            'valor_punto_soles' => $valorPuntoSoles,
            'pasivo_financiero_estimado_soles' => round($pasivoVigente * $valorPuntoSoles, 2),
            'costo_real_canjeado_soles' => round($canjeados * $valorPuntoSoles, 2),
        ]);
    }

    public function segmentacionUsuarios()
    {
        $porTipo = UsuarioFidelidad::select('tipo_usuario', DB::raw('count(*) as total'))
            ->groupBy('tipo_usuario')->get();

        $porSede = UsuarioFidelidad::select('sede', DB::raw('count(*) as total'))
            ->groupBy('sede')->get();

        $porNivel = DB::table('usuarios_niveles')
            ->join('niveles_fidelidad', 'usuarios_niveles.nivel_id', '=', 'niveles_fidelidad.id')
            ->select('niveles_fidelidad.nombre', DB::raw('count(*) as total'))
            ->groupBy('niveles_fidelidad.nombre', 'niveles_fidelidad.orden')
            ->orderBy('niveles_fidelidad.orden')
            ->get();

        return response()->json(['por_tipo_usuario' => $porTipo, 'por_sede' => $porSede, 'por_nivel' => $porNivel]);
    }

    protected function usuariosActivos(string $desde, string $hasta): int
    {
        return UsuarioFidelidad::whereBetween('ultimo_acceso', [$desde, $hasta . ' 23:59:59'])->count();
    }

    /**
     * Redemption rate = (usuarios que canjearon al menos 1 vez en el
     * período) / (usuarios con saldo de puntos > 0).
     */
    protected function tasaRedencion(string $desde, string $hasta): array
    {
        $usuariosConSaldo = DB::table('billeteras_puntos')->where('saldo_actual', '>', 0)->count()
            + DB::table('canjes')->whereBetween('created_at', [$desde, $hasta . ' 23:59:59'])->distinct('usuario_id')->count('usuario_id');

        $usuariosQueCanjearon = Canje::whereBetween('created_at', [$desde, $hasta . ' 23:59:59'])
            ->distinct('usuario_id')->count('usuario_id');

        $base = max($usuariosConSaldo, 1);

        return [
            'usuarios_elegibles' => $usuariosConSaldo,
            'usuarios_que_canjearon' => $usuariosQueCanjearon,
            'porcentaje' => round(($usuariosQueCanjearon / $base) * 100, 2),
        ];
    }

    /**
     * Breakage rate = % de puntos emitidos que expiraron sin usarse.
     */
    protected function breakage(): array
    {
        $emitidos = (int) TransaccionPuntos::where('tipo', TransaccionPuntos::TIPO_ACUMULACION)->sum('puntos');
        $expirados = abs((int) TransaccionPuntos::where('tipo', TransaccionPuntos::TIPO_EXPIRACION)->sum('puntos'));

        return [
            'puntos_emitidos' => $emitidos,
            'puntos_expirados' => $expirados,
            'breakage_rate_porcentaje' => $emitidos > 0 ? round(($expirados / $emitidos) * 100, 2) : 0,
        ];
    }

    protected function puntosEmitidos(string $desde, string $hasta): int
    {
        return (int) TransaccionPuntos::where('tipo', TransaccionPuntos::TIPO_ACUMULACION)
            ->whereBetween('created_at', [$desde, $hasta . ' 23:59:59'])->sum('puntos');
    }

    protected function puntosCanjeados(string $desde, string $hasta): int
    {
        return abs((int) TransaccionPuntos::where('tipo', TransaccionPuntos::TIPO_CANJE)
            ->whereBetween('created_at', [$desde, $hasta . ' 23:59:59'])->sum('puntos'));
    }
}
