<?php

namespace App\Http\Controllers\Api\Points;

use App\Http\Controllers\Controller;
use App\Services\EngagementPointsService;
use Illuminate\Http\Request;

class PointsActionController extends Controller
{
    public function __construct(protected EngagementPointsService $engagement)
    {
    }

    public function acciones()
    {
        return response()->json([
            'items' => $this->engagement->accionesDisponibles()->values(),
            'expiracion' => [
                'modo' => config('fidelidad.puntos_expiracion_modo', 'semestre'),
                'mensaje' => 'Los puntos acumulados vencen al inicio del siguiente ciclo académico.',
            ],
        ]);
    }

    public function claim(Request $request)
    {
        $data = $request->validate([
            'codigo' => 'required|string|max:80',
            'referencia' => 'nullable|string|max:180',
            'valor' => 'nullable|integer|min:1|max:100000',
            'metadata' => 'nullable|array',
        ]);

        $usuario = $request->attributes->get('upeu_user');
        $resultado = $this->engagement->aplicarAccion(
            $usuario,
            $data['codigo'],
            $data['referencia'] ?? null,
            (int) ($data['valor'] ?? 1),
            $data['metadata'] ?? []
        );

        return response()->json($resultado, $resultado['ok'] ? 201 : 200);
    }

    public function checkin(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');
        return response()->json($this->engagement->aplicarAccion($usuario, 'checkin_diario'), 201);
    }

    public function review(Request $request)
    {
        $data = $request->validate([
            'beneficio_id' => 'required|integer|exists:beneficios,id',
            'estrellas' => 'required|integer|min:1|max:5',
            'comentario' => 'nullable|string|max:500',
        ]);

        $usuario = $request->attributes->get('upeu_user');
        return response()->json($this->engagement->registrarReview(
            $usuario,
            (int) $data['beneficio_id'],
            (int) $data['estrellas'],
            $data['comentario'] ?? null
        ), 201);
    }

    public function qrEvent(Request $request)
    {
        $data = $request->validate([
            'qr_code' => 'required|string|max:180',
            'tipo' => 'nullable|string|max:80',
        ]);
        $usuario = $request->attributes->get('upeu_user');
        return response()->json($this->engagement->aplicarAccion(
            $usuario,
            'asistencia_evento_qr',
            'evento:' . $data['qr_code'],
            1,
            ['tipo' => $data['tipo'] ?? 'evento_institucional']
        ), 201);
    }

    public function wellnessSteps(Request $request)
    {
        $data = $request->validate([
            'steps' => 'required|integer|min:100|max:100000',
            'week' => 'nullable|string|max:30',
        ]);
        $usuario = $request->attributes->get('upeu_user');
        return response()->json($this->engagement->aplicarAccion(
            $usuario,
            'reto_pasos',
            'steps:' . ($data['week'] ?? now()->format('o-W')),
            (int) $data['steps'],
            ['steps' => (int) $data['steps']]
        ), 201);
    }

    public function recycling(Request $request)
    {
        $data = $request->validate([
            'station_code' => 'required|string|max:80',
            'quantity' => 'nullable|integer|min:1|max:100',
        ]);
        $usuario = $request->attributes->get('upeu_user');
        return response()->json($this->engagement->aplicarAccion(
            $usuario,
            'reciclaje_qr',
            'reciclaje:' . now()->toDateString() . ':' . $data['station_code'],
            (int) ($data['quantity'] ?? 1),
            ['station_code' => $data['station_code']]
        ), 201);
    }
}
