<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\SegmentoUsuario;
use App\Models\UsuarioFidelidad;
use Illuminate\Http\Request;

class SegmentoController extends Controller
{
    public function index()
    {
        return response()->json(SegmentoUsuario::withCount('usuarios')->orderBy('nombre')->get());
    }

    public function store(Request $request)
    {
        $datos = $request->validate([
            'nombre' => 'required|string|max:150',
            'descripcion' => 'nullable|string',
            'criterio_json' => 'nullable|array',
            'es_dinamico' => 'nullable|boolean',
        ]);

        $datos['slug'] = \Illuminate\Support\Str::slug($datos['nombre']);
        $segmento = SegmentoUsuario::create($datos);

        if (! empty($datos['es_dinamico']) && ! empty($datos['criterio_json'])) {
            $this->aplicarCriterioDinamico($segmento);
        }

        return response()->json($segmento, 201);
    }

    /**
     * POST /api/admin/segmentos/{segmento}/miembros
     * Asignación manual de usuarios a un segmento (clúster).
     */
    public function agregarMiembros(Request $request, SegmentoUsuario $segmento)
    {
        $datos = $request->validate([
            'usuario_ids' => 'required|array|min:1',
            'usuario_ids.*' => 'integer|exists:usuarios_fidelidad,id',
        ]);

        $segmento->usuarios()->syncWithoutDetaching($datos['usuario_ids']);

        return response()->json([
            'message' => count($datos['usuario_ids']) . ' usuario(s) agregados al segmento.',
            'segmento' => $segmento->fresh()->loadCount('usuarios'),
        ]);
    }

    public function quitarMiembro(SegmentoUsuario $segmento, UsuarioFidelidad $usuario)
    {
        $segmento->usuarios()->detach($usuario->id);
        return response()->json(['message' => 'Usuario removido del segmento.']);
    }

    /**
     * Ejemplo de criterio dinámico soportado:
     * { "inactividad_dias": 60 } -> usuarios sin transacciones en N días
     * { "tipo_usuario": "estudiante", "sede": "Lima" } -> filtro directo
     */
    protected function aplicarCriterioDinamico(SegmentoUsuario $segmento): void
    {
        $criterio = $segmento->criterio_json;
        $query = UsuarioFidelidad::query();

        if (isset($criterio['inactividad_dias'])) {
            $query->where(function ($q) use ($criterio) {
                $q->where('ultimo_acceso', '<', now()->subDays($criterio['inactividad_dias']))
                  ->orWhereNull('ultimo_acceso');
            });
        }

        if (isset($criterio['tipo_usuario'])) {
            $query->where('tipo_usuario', $criterio['tipo_usuario']);
        }

        if (isset($criterio['sede'])) {
            $query->where('sede', $criterio['sede']);
        }

        $usuarioIds = $query->pluck('id');
        $segmento->usuarios()->syncWithoutDetaching($usuarioIds);
    }
}
