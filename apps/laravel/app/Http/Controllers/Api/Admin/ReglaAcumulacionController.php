<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\ReglaAcumulacion;
use Illuminate\Http\Request;

class ReglaAcumulacionController extends Controller
{
    public function index()
    {
        return response()->json(
            ReglaAcumulacion::with(['categoria', 'marca'])->orderByDesc('prioridad')->get()
        );
    }

    public function store(Request $request)
    {
        $datos = $request->validate([
            'nombre' => 'required|string|max:150',
            'ratio_puntos_por_moneda' => 'required|numeric|min:0',
            'multiplicador' => 'nullable|numeric|min:0.01',
            'categoria_id' => 'nullable|integer|exists:categorias_beneficio,id',
            'marca_id' => 'nullable|integer|exists:marcas,id',
            'segmento_objetivo' => 'nullable|string',
            'dias_semana_aplicable' => 'nullable|array',
            'vigencia_inicio' => 'nullable|date',
            'vigencia_fin' => 'nullable|date|after_or_equal:vigencia_inicio',
            'prioridad' => 'nullable|integer|min:0',
            'activo' => 'nullable|boolean',
        ]);

        $regla = ReglaAcumulacion::create($datos);
        return response()->json($regla, 201);
    }

    public function update(Request $request, ReglaAcumulacion $regla)
    {
        $datos = $request->validate([
            'nombre' => 'sometimes|string|max:150',
            'ratio_puntos_por_moneda' => 'sometimes|numeric|min:0',
            'multiplicador' => 'sometimes|numeric|min:0.01',
            'categoria_id' => 'nullable|integer|exists:categorias_beneficio,id',
            'marca_id' => 'nullable|integer|exists:marcas,id',
            'segmento_objetivo' => 'nullable|string',
            'dias_semana_aplicable' => 'nullable|array',
            'vigencia_inicio' => 'nullable|date',
            'vigencia_fin' => 'nullable|date',
            'prioridad' => 'sometimes|integer|min:0',
            'activo' => 'sometimes|boolean',
        ]);

        $regla->update($datos);
        return response()->json($regla);
    }

    public function destroy(ReglaAcumulacion $regla)
    {
        $regla->delete();
        return response()->json(['message' => 'Regla eliminada.']);
    }
}
