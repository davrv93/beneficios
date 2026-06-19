<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\AccionPuntos;
use Illuminate\Http\Request;

class PointActionAdminController extends Controller
{
    public function index(Request $request)
    {
        $query = AccionPuntos::query()
            ->when($request->filled('tipo_esfuerzo'), fn ($q) => $q->where('tipo_esfuerzo', $request->input('tipo_esfuerzo')))
            ->when($request->filled('activo'), fn ($q) => $q->where('activo', filter_var($request->input('activo'), FILTER_VALIDATE_BOOLEAN)))
            ->orderBy('tipo_esfuerzo')
            ->orderBy('nombre');

        return response()->json([
            'data' => $query->get(),
            'meta' => [
                'tipos_esfuerzo' => [
                    'app' => 'Exploración y uso de la app',
                    'academico' => 'Actividad institucional y académica',
                    'bienestar' => 'Hábitos saludables',
                    'sostenibilidad' => 'Campus verde / reciclaje',
                    'comunidad' => 'Voluntariado y responsabilidad social',
                ],
                'frecuencias' => [
                    'once' => 'Una sola vez',
                    'daily' => 'Diario',
                    'weekly' => 'Semanal',
                    'monthly' => 'Mensual',
                    'semester' => 'Semestral',
                    'none' => 'Sin periodo fijo',
                ],
            ],
        ]);
    }

    public function store(Request $request)
    {
        $datos = $this->validar($request);

        $datos['codigo'] = strtolower(trim($datos['codigo']));
        $datos['metadata'] = $datos['metadata'] ?? null;

        $accion = AccionPuntos::create($datos);

        return response()->json([
            'message' => 'Actividad de puntos creada correctamente.',
            'data' => $accion,
        ], 201);
    }

    public function show(AccionPuntos $acciones_punto)
    {
        return response()->json(['data' => $acciones_punto]);
    }

    public function update(Request $request, AccionPuntos $acciones_punto)
    {
        $datos = $this->validar($request, $acciones_punto->id);

        if (isset($datos['codigo'])) {
            $datos['codigo'] = strtolower(trim($datos['codigo']));
        }

        $acciones_punto->update($datos);

        return response()->json([
            'message' => 'Actividad de puntos actualizada correctamente.',
            'data' => $acciones_punto->fresh(),
        ]);
    }

    public function destroy(AccionPuntos $acciones_punto)
    {
        $acciones_punto->update(['activo' => false]);

        return response()->json([
            'message' => 'Actividad desactivada. Se conserva el historial.',
            'data' => $acciones_punto->fresh(),
        ]);
    }

    private function validar(Request $request, ?int $id = null): array
    {
        $unique = 'unique:acciones_puntos,codigo';
        if ($id) {
            $unique .= ',' . $id;
        }

        return $request->validate([
            'codigo' => ['required', 'string', 'max:80', $unique],
            'nombre' => 'required|string|max:180',
            'descripcion' => 'nullable|string',
            'tipo_esfuerzo' => 'required|string|max:60',
            'puntos_base' => 'required|integer|min:0|max:100000',
            'frecuencia_limite' => 'required|string|in:once,daily,weekly,monthly,semester,none',
            'max_por_periodo' => 'required|integer|min:1|max:100000',
            'requiere_validacion' => 'nullable|boolean',
            'activo' => 'nullable|boolean',
            'metadata' => 'nullable|array',
        ]);
    }
}
