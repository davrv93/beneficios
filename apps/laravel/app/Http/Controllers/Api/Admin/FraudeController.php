<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\AlertaFraude;
use Illuminate\Http\Request;

class FraudeController extends Controller
{
    public function index(Request $request)
    {
        $query = AlertaFraude::with('usuario')->orderByDesc('created_at');

        if ($estado = $request->query('estado')) {
            $query->where('estado', $estado);
        }
        if ($severidad = $request->query('severidad')) {
            $query->where('severidad', $severidad);
        }

        return response()->json($query->paginate((int) $request->input('per_page', 25)));
    }

    /**
     * PATCH /api/admin/fraude/{alerta}/revisar
     * body: { decision: 'falso_positivo' | 'confirmar' | 'bloquear_cuenta' }
     */
    public function revisar(Request $request, AlertaFraude $alerta)
    {
        $request->validate(['decision' => 'required|in:falso_positivo,confirmar,bloquear_cuenta']);

        $admin = $request->attributes->get('upeu_user');

        $estado = match ($request->input('decision')) {
            'falso_positivo' => AlertaFraude::ESTADO_REVISADA_FALSO_POSITIVO,
            'confirmar' => AlertaFraude::ESTADO_CONFIRMADA,
            'bloquear_cuenta' => AlertaFraude::ESTADO_CUENTA_BLOQUEADA,
        };

        $alerta->update([
            'estado' => $estado,
            'revisada_por_admin_id' => $admin->id,
            'revisada_en' => now(),
        ]);

        return response()->json(['message' => 'Alerta actualizada.', 'alerta' => $alerta]);
    }
}
