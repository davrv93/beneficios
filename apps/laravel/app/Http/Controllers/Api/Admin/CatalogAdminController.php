<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Beneficio;
use App\Models\CategoriaBeneficio;
use App\Models\Marca;
use App\Models\VoucherDigital;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class CatalogAdminController extends Controller
{
    public function options()
    {
        return response()->json([
            'categorias' => CategoriaBeneficio::query()
                ->orderBy('orden')
                ->orderBy('nombre')
                ->get(['id', 'nombre', 'slug', 'grupo_catalogo', 'activo']),
            'marcas' => Marca::query()
                ->orderBy('nombre')
                ->get(['id', 'nombre', 'slug', 'activo']),
            'grupos_catalogo' => [
                'alimentacion' => 'Alimentación',
                'salud' => 'Salud',
                'educacion' => 'Educación',
                'tecnologia' => 'Tecnología',
            ],
            'tipos_recompensa_universidad' => [
                'merchandising' => 'Merchandising UPeU',
                'internet' => 'Horas de internet',
                'pension' => 'Descuento en pensión',
                'matricula' => 'Descuento en matrícula',
                'comedor' => 'Vale para comedor',
                'biblioteca' => 'Biblioteca / servicios académicos',
            ],
            'campus' => [
                'lima' => 'Lima',
                'juliaca' => 'Juliaca',
                'tarapoto' => 'Tarapoto',
            ],
        ]);
    }

    public function index(Request $request)
    {
        $query = Beneficio::with(['categoria', 'marca'])
            ->when($request->boolean('solo_bajo_stock'), function ($q) {
                $q->where('stock_ilimitado', false)->where('stock', '<=', 10);
            })
            ->when($request->filled('categoria_id'), fn ($q) => $q->where('categoria_id', $request->input('categoria_id')))
            ->when($request->filled('marca_id'), fn ($q) => $q->where('marca_id', $request->input('marca_id')))
            ->when($request->filled('activo'), fn ($q) => $q->where('activo', filter_var($request->input('activo'), FILTER_VALIDATE_BOOLEAN)))
            ->when($request->filled('q'), function ($q) use ($request) {
                $term = '%' . $request->input('q') . '%';
                $q->where(function ($qq) use ($term) {
                    $qq->where('nombre', 'ilike', $term)
                        ->orWhere('descripcion', 'ilike', $term)
                        ->orWhere('subtitulo', 'ilike', $term);
                });
            })
            ->orderByDesc('created_at');

        return response()->json($query->paginate((int) $request->input('per_page', 25)));
    }

    public function store(Request $request)
    {
        $datos = $this->validarBeneficio($request);

        $datos['slug'] = $this->slugDisponible($datos['nombre']);
        $datos['stock'] = $datos['stock_ilimitado'] ? 0 : (int) ($datos['stock'] ?? 0);
        $datos['etiquetas'] = $this->normalizarEtiquetas($datos['etiquetas'] ?? null);
        $datos['metadata'] = $datos['metadata'] ?? null;

        $beneficio = Beneficio::create($datos);

        return response()->json([
            'message' => 'Beneficio creado correctamente.',
            'data' => $beneficio->load(['categoria', 'marca']),
        ], 201);
    }

    public function show(Beneficio $beneficio)
    {
        return response()->json(['data' => $beneficio->load(['categoria', 'marca'])]);
    }

    public function update(Request $request, Beneficio $beneficio)
    {
        $datos = $this->validarBeneficio($request, true);

        if (array_key_exists('stock_ilimitado', $datos) && $datos['stock_ilimitado']) {
            $datos['stock'] = 0;
        }

        if (array_key_exists('etiquetas', $datos)) {
            $datos['etiquetas'] = $this->normalizarEtiquetas($datos['etiquetas']);
        }

        $beneficio->update($datos);

        return response()->json([
            'message' => 'Beneficio actualizado correctamente.',
            'data' => $beneficio->fresh()->load(['categoria', 'marca']),
        ]);
    }

    public function destroy(Beneficio $beneficio)
    {
        $beneficio->update(['activo' => false]);

        return response()->json([
            'message' => 'Beneficio desactivado. Se conserva historial de canjes.',
            'data' => $beneficio->fresh(),
        ]);
    }

    public function storeCategoria(Request $request)
    {
        $datos = $request->validate([
            'nombre' => 'required|string|max:100',
            'grupo_catalogo' => 'required|string|in:alimentacion,salud,educacion,tecnologia',
            'descripcion' => 'nullable|string',
            'icono' => 'nullable|string|max:50',
            'orden' => 'nullable|integer|min:0|max:9999',
            'activo' => 'nullable|boolean',
        ]);

        $slug = Str::slug($datos['nombre']);

        $categoria = CategoriaBeneficio::updateOrCreate(
            ['slug' => $slug],
            [
                'nombre' => $datos['nombre'],
                'grupo_catalogo' => $datos['grupo_catalogo'],
                'descripcion' => $datos['descripcion'] ?? null,
                'icono' => $datos['icono'] ?? null,
                'orden' => $datos['orden'] ?? 0,
                'activo' => $datos['activo'] ?? true,
            ]
        );

        return response()->json([
            'message' => 'Categoría guardada correctamente.',
            'data' => $categoria,
        ], 201);
    }

    public function storeMarca(Request $request)
    {
        $datos = $request->validate([
            'nombre' => 'required|string|max:150',
            'logo_url' => 'nullable|url',
            'descripcion' => 'nullable|string',
            'activo' => 'nullable|boolean',
        ]);

        $slug = Str::slug($datos['nombre']);

        $marca = Marca::updateOrCreate(
            ['slug' => $slug],
            [
                'nombre' => $datos['nombre'],
                'logo_url' => $datos['logo_url'] ?? null,
                'descripcion' => $datos['descripcion'] ?? null,
                'activo' => $datos['activo'] ?? true,
            ]
        );

        return response()->json([
            'message' => 'Proveedor/marca guardado correctamente.',
            'data' => $marca,
        ], 201);
    }

    public function cargarVouchers(Request $request, Beneficio $beneficio)
    {
        $datos = $request->validate([
            'codigos' => 'required|array|min:1',
            'codigos.*' => 'required|string',
            'tipo_codigo' => 'nullable|in:qr,codigo_barras,alfanumerico',
            'fecha_expiracion' => 'nullable|date',
        ]);

        $creados = DB::transaction(function () use ($beneficio, $datos) {
            $filas = collect($datos['codigos'])->map(fn ($codigo) => [
                'beneficio_id' => $beneficio->id,
                'codigo' => trim($codigo),
                'tipo_codigo' => $datos['tipo_codigo'] ?? 'alfanumerico',
                'estado' => VoucherDigital::ESTADO_DISPONIBLE,
                'fecha_expiracion' => $datos['fecha_expiracion'] ?? null,
                'created_at' => now(),
                'updated_at' => now(),
            ])->toArray();

            VoucherDigital::insert($filas);

            if (! $beneficio->stock_ilimitado) {
                $beneficio->increment('stock', count($filas));
            }

            return count($filas);
        });

        return response()->json(['message' => "{$creados} vouchers cargados correctamente."], 201);
    }

    private function validarBeneficio(Request $request, bool $partial = false): array
    {
        $sometimes = $partial ? 'sometimes|' : '';

        return $request->validate([
            'categoria_id' => $sometimes . 'required|integer|exists:categorias_beneficio,id',
            'marca_id' => $sometimes . 'required|integer|exists:marcas,id',
            'nombre' => $sometimes . 'required|string|max:200',
            'subtitulo' => 'nullable|string|max:180',
            'descripcion' => 'nullable|string',
            'imagen_url' => 'nullable|url',
            'tipo' => $sometimes . 'required|in:digital,fisico',
            'modo_canje' => $sometimes . 'required|in:puntos,mixto',
            'puntos_requeridos' => $sometimes . 'required|integer|min:0|max:10000000',
            'precio_efectivo_complemento' => 'nullable|numeric|min:0',
            'stock' => 'nullable|integer|min:0|max:10000000',
            'stock_ilimitado' => 'nullable|boolean',
            'vigencia_inicio' => 'nullable|date',
            'vigencia_fin' => 'nullable|date|after_or_equal:vigencia_inicio',
            'segmento_objetivo' => 'nullable|string|max:100',
            'nivel_minimo_requerido' => 'nullable|integer|exists:niveles_fidelidad,id',
            'activo' => 'nullable|boolean',
            'destacado' => 'nullable|boolean',
            'tasa_breakage_estimada' => 'nullable|numeric|min:0|max:100',
            'etiquetas' => 'nullable',
            'es_recompensa_universidad' => 'nullable|boolean',
            'tipo_recompensa_universidad' => 'nullable|string|max:80',
            'campus' => 'nullable|string|max:80',
            'prioridad_geo' => 'nullable|integer|min:0|max:100',
            'metadata' => 'nullable|array',
        ]);
    }

    private function normalizarEtiquetas($etiquetas): ?array
    {
        if ($etiquetas === null || $etiquetas === '') {
            return null;
        }

        if (is_array($etiquetas)) {
            return array_values(array_filter(array_map('trim', $etiquetas)));
        }

        return collect(explode(',', (string) $etiquetas))
            ->map(fn ($e) => trim($e))
            ->filter()
            ->values()
            ->all();
    }

    private function slugDisponible(string $nombre): string
    {
        $base = Str::slug($nombre);
        $slug = $base;
        $i = 1;

        while (Beneficio::where('slug', $slug)->exists()) {
            $slug = $base . '-' . $i++;
        }

        return $slug;
    }
}
