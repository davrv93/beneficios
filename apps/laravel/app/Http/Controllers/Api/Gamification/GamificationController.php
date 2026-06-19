<?php

namespace App\Http\Controllers\Api\Gamification;

use App\Http\Controllers\Controller;
use App\Models\Mision;
use App\Models\NivelFidelidad;
use App\Models\UsuarioMision;
use App\Services\NivelService;
use Illuminate\Http\Request;

class GamificationController extends Controller
{
    public function __construct(protected NivelService $niveles)
    {
    }

    /**
     * GET /api/gamification/nivel
     * Nivel actual + barra de progreso hacia el siguiente.
     */
    public function nivel(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');
        return response()->json($this->niveles->progresoSiguienteNivel($usuario));
    }

    public function niveles()
    {
        return response()->json(NivelFidelidad::where('activo', true)->orderBy('orden')->get());
    }

    /**
     * GET /api/gamification/misiones
     * Misiones vigentes + progreso del usuario en cada una.
     */
    public function misiones(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');

        $misiones = Mision::where('activo', true)->get()->filter(fn ($m) => $m->vigente());

        $progresos = UsuarioMision::where('usuario_id', $usuario->id)
            ->whereIn('mision_id', $misiones->pluck('id'))
            ->get()
            ->keyBy('mision_id');

        $resultado = $misiones->map(function (Mision $mision) use ($progresos) {
            $progreso = $progresos->get($mision->id);
            return [
                'id' => $mision->id,
                'nombre' => $mision->nombre,
                'descripcion' => $mision->descripcion,
                'meta_valor' => $mision->meta_valor,
                'puntos_recompensa' => $mision->puntos_recompensa,
                'progreso_actual' => $progreso?->progreso_actual ?? 0,
                'completada' => $progreso?->completada ?? false,
                'porcentaje' => min(100, round((($progreso?->progreso_actual ?? 0) / max(1, $mision->meta_valor)) * 100)),
            ];
        });

        return response()->json($resultado->values());
    }
}
