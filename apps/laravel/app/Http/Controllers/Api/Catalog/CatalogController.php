<?php

namespace App\Http\Controllers\Api\Catalog;

use App\Http\Controllers\Controller;
use App\Models\Beneficio;
use App\Models\CategoriaBeneficio;
use App\Models\Marca;
use App\Models\TiendaFisica;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class CatalogController extends Controller
{
    /**
     * GET /api/catalog/beneficios
     * Filtros: categoria, marca, puntos_min, puntos_max, q (búsqueda),
     * lat/lng/radio_km (cerca de mí), nivel_usuario (auto-filtrado por elegibilidad).
     */
    public function index(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');

        $query = Beneficio::query()
            ->with(['categoria', 'marca', 'nivelMinimo'])
            ->where('activo', true)
            ->where(function ($q) {
                $hoy = now()->toDateString();
                $q->whereNull('vigencia_inicio')->orWhere('vigencia_inicio', '<=', $hoy);
            })
            ->where(function ($q) {
                $hoy = now()->toDateString();
                $q->whereNull('vigencia_fin')->orWhere('vigencia_fin', '>=', $hoy);
            });

        if ($categoriaSlug = $request->query('categoria')) {
            $query->whereHas('categoria', fn ($q) => $q->where('slug', $categoriaSlug));
        }

        if ($grupo = $request->query('grupo')) {
            $query->whereHas('categoria', function ($q) use ($grupo) {
                $q->where('grupo_catalogo', $grupo)->orWhere('slug', $grupo);
            });
        }

        if ($request->boolean('recompensas_upeu')) {
            $query->where('es_recompensa_universidad', true);
        }

        if ($marcaSlug = $request->query('marca')) {
            $query->whereHas('marca', fn ($q) => $q->where('slug', $marcaSlug));
        }

        if ($puntosMin = $request->query('puntos_min')) {
            $query->where('puntos_requeridos', '>=', (int) $puntosMin);
        }

        if ($puntosMax = $request->query('puntos_max')) {
            $query->where('puntos_requeridos', '<=', (int) $puntosMax);
        }

        if ($tipo = $request->query('tipo')) {
            $query->where('tipo', $tipo);
        }

        if ($q = $request->query('q')) {
            $query->where(function ($sub) use ($q) {
                $sub->where('nombre', 'ILIKE', "%{$q}%")
                    ->orWhere('descripcion', 'ILIKE', "%{$q}%")
                    ->orWhereHas('marca', fn ($m) => $m->where('nombre', 'ILIKE', "%{$q}%"));
            });
        }

        if ($request->query('destacados') === 'true') {
            $query->where('destacado', true);
        }

        // Filtra por nivel mínimo si el usuario está autenticado.
        if ($usuario) {
            $nivelOrdenUsuario = $usuario->nivelActual?->nivel?->orden ?? 0;
            $query->where(function ($q) use ($nivelOrdenUsuario) {
                $q->whereNull('nivel_minimo_requerido')
                  ->orWhereHas('nivelMinimo', fn ($n) => $n->where('orden', '<=', $nivelOrdenUsuario));
            });
        }

        if ($request->filled('lat') && $request->filled('lng')) {
            $lat = (float) $request->query('lat');
            $lng = (float) $request->query('lng');
            $radioKm = (float) $request->query('radio_km', 5);
            $distanciaSql = TiendaFisica::selectDistanciaSql($lat, $lng);
            $marcasCercanas = TiendaFisica::query()
                ->select('marca_id')
                ->selectRaw("{$distanciaSql} / 1000 AS distancia_km")
                ->where('activo', true)
                ->havingRaw("{$distanciaSql} / 1000 <= ?", [$radioKm])
                ->pluck('marca_id')
                ->unique();

            $query->whereIn('marca_id', $marcasCercanas);
        }

        $beneficios = $query->orderByDesc('destacado')
            ->orderByDesc('es_recompensa_universidad')
            ->orderBy('prioridad_geo')
            ->orderBy('puntos_requeridos')
            ->paginate((int) $request->input('per_page', 20));

        return response()->json($beneficios);
    }

    public function inteligente(Request $request)
    {
        $lat = $request->filled('lat') ? (float) $request->query('lat') : null;
        $lng = $request->filled('lng') ? (float) $request->query('lng') : null;
        $radioKm = (float) $request->query('radio_km', 5);

        $categorias = CategoriaBeneficio::where('activo', true)
            ->orderBy('orden')
            ->get()
            ->map(function ($categoria) {
                return [
                    'id' => $categoria->id,
                    'nombre' => $categoria->nombre,
                    'slug' => $categoria->slug,
                    'grupo_catalogo' => $categoria->grupo_catalogo ?: $categoria->slug,
                    'icono' => $categoria->icono,
                    'beneficios_count' => Beneficio::where('categoria_id', $categoria->id)->where('activo', true)->count(),
                ];
            });

        $recompensasUniversidad = Beneficio::where('activo', true)
            ->where('es_recompensa_universidad', true)
            ->with(['categoria', 'marca'])
            ->orderBy('puntos_requeridos')
            ->limit(8)
            ->get();

        $cercanos = collect();
        if ($lat !== null && $lng !== null) {
            $distanciaSql = TiendaFisica::selectDistanciaSql($lat, $lng);
            $tiendas = TiendaFisica::query()
                ->selectRaw("tiendas_fisicas.*, {$distanciaSql} / 1000 AS distancia_km")
                ->where('activo', true)
                ->havingRaw("{$distanciaSql} / 1000 <= ?", [$radioKm])
                ->orderBy('distancia_km')
                ->with('marca')
                ->limit(12)
                ->get();

            $beneficios = Beneficio::where('activo', true)
                ->whereIn('marca_id', $tiendas->pluck('marca_id')->unique())
                ->with(['categoria', 'marca'])
                ->get();

            $cercanos = $beneficios->map(function ($beneficio) use ($tiendas) {
                $tienda = $tiendas->firstWhere('marca_id', $beneficio->marca_id);
                $beneficio->distancia_km = $tienda ? round((float) $tienda->distancia_km, 2) : null;
                $beneficio->tienda_cercana = $tienda;
                return $beneficio;
            })->sortBy('distancia_km')->values();
        }

        return response()->json([
            'categorias' => $categorias,
            'grupos' => ['alimentacion', 'salud', 'educacion', 'tecnologia'],
            'recompensas_universidad' => $recompensasUniversidad,
            'cercanos' => $cercanos,
            'geo' => [
                'lat' => $lat,
                'lng' => $lng,
                'radio_km' => $radioKm,
                'mensaje' => $lat === null ? 'Envía lat/lng para mostrar beneficios físicamente cercanos.' : 'Beneficios ordenados por distancia.',
            ],
        ]);
    }

    public function recompensasUniversidad()
    {
        return response()->json(Beneficio::where('activo', true)
            ->where('es_recompensa_universidad', true)
            ->with(['categoria', 'marca'])
            ->orderBy('puntos_requeridos')
            ->get());
    }

    public function show(Request $request, Beneficio $beneficio)
    {
        $beneficio->load(['categoria', 'marca', 'nivelMinimo']);
        return response()->json($beneficio);
    }

    public function categorias()
    {
        return response()->json(CategoriaBeneficio::where('activo', true)->orderBy('orden')->get());
    }

    public function marcas()
    {
        return response()->json(Marca::where('activo', true)->orderBy('nombre')->get());
    }

    /**
     * GET /api/catalog/cerca-de-mi?lat=..&lng=..&radio_km=5
     * Beneficios disponibles en tiendas físicas dentro de un radio dado.
     */
    public function cercaDeMi(Request $request)
    {
        $request->validate([
            'lat' => 'required|numeric',
            'lng' => 'required|numeric',
            'radio_km' => 'nullable|numeric',
        ]);

        $lat = (float) $request->query('lat');
        $lng = (float) $request->query('lng');
        $radioKm = (float) $request->query('radio_km', 5);

        $distanciaSql = TiendaFisica::selectDistanciaSql($lat, $lng);

        $tiendas = TiendaFisica::query()
            ->selectRaw("tiendas_fisicas.*, {$distanciaSql} / 1000 AS distancia_km")
            ->where('activo', true)
            ->havingRaw("{$distanciaSql} / 1000 <= ?", [$radioKm])
            ->orderBy('distancia_km')
            ->with('marca')
            ->get();

        $marcaIds = $tiendas->pluck('marca_id')->unique();

        $beneficios = Beneficio::where('activo', true)
            ->whereIn('marca_id', $marcaIds)
            ->with(['categoria', 'marca'])
            ->get();

        return response()->json([
            'tiendas_cercanas' => $tiendas,
            'beneficios' => $beneficios,
        ]);
    }
}
