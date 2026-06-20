#!/usr/bin/env bash
set -euo pipefail

echo "== Admin: beneficios del catálogo + actividades de puntos =="

if [ ! -d apps/laravel ] || [ ! -d apps/react ]; then
  echo "ERROR: ejecuta este script desde la raíz de upeu-fidelidad."
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
mkdir -p "backups/admin_catalog_points_${STAMP}"

echo "== 1. Backup de archivos que se van a modificar =="
cp apps/laravel/routes/api.php "backups/admin_catalog_points_${STAMP}/api.php.bak"
[ -f apps/laravel/app/Http/Controllers/Api/Admin/CatalogAdminController.php ] && cp apps/laravel/app/Http/Controllers/Api/Admin/CatalogAdminController.php "backups/admin_catalog_points_${STAMP}/CatalogAdminController.php.bak"
[ -f apps/react/src/App.tsx ] && cp apps/react/src/App.tsx "backups/admin_catalog_points_${STAMP}/App.tsx.bak"
[ -f apps/react/src/components/layout/LayoutAdmin.tsx ] && cp apps/react/src/components/layout/LayoutAdmin.tsx "backups/admin_catalog_points_${STAMP}/LayoutAdmin.tsx.bak"
[ -f apps/react/src/pages/admin/CatalogoAdmin.tsx ] && cp apps/react/src/pages/admin/CatalogoAdmin.tsx "backups/admin_catalog_points_${STAMP}/CatalogoAdmin.tsx.bak"

echo "== 2. Asegurando columnas/tablas sin borrar data =="
docker compose exec -T postgres psql -U "${POSTGRES_USER:-fidelidad_user}" -d "${POSTGRES_DB:-upeu_fidelidad}" <<'SQL'
ALTER TABLE categorias_beneficio
ADD COLUMN IF NOT EXISTS grupo_catalogo VARCHAR(60) NULL,
ADD COLUMN IF NOT EXISTS descripcion TEXT NULL;

ALTER TABLE marcas
ADD COLUMN IF NOT EXISTS tipo_proveedor VARCHAR(60) NOT NULL DEFAULT 'externo';

ALTER TABLE beneficios
ADD COLUMN IF NOT EXISTS subtitulo VARCHAR(180) NULL,
ADD COLUMN IF NOT EXISTS etiquetas JSONB NULL,
ADD COLUMN IF NOT EXISTS es_recompensa_universidad BOOLEAN NOT NULL DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS tipo_recompensa_universidad VARCHAR(80) NULL,
ADD COLUMN IF NOT EXISTS campus VARCHAR(80) NULL,
ADD COLUMN IF NOT EXISTS prioridad_geo SMALLINT NOT NULL DEFAULT 50,
ADD COLUMN IF NOT EXISTS metadata JSONB NULL;

CREATE TABLE IF NOT EXISTS acciones_puntos (
    id BIGSERIAL PRIMARY KEY,
    codigo VARCHAR(80) NOT NULL UNIQUE,
    nombre VARCHAR(180) NOT NULL,
    descripcion TEXT NULL,
    tipo_esfuerzo VARCHAR(60) NOT NULL DEFAULT 'app',
    puntos_base INTEGER NOT NULL,
    frecuencia_limite VARCHAR(30) NOT NULL DEFAULT 'daily',
    max_por_periodo INTEGER NOT NULL DEFAULT 1,
    requiere_validacion BOOLEAN NOT NULL DEFAULT FALSE,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    metadata JSONB NULL,
    created_at TIMESTAMP NULL,
    updated_at TIMESTAMP NULL
);

CREATE INDEX IF NOT EXISTS acciones_puntos_tipo_esfuerzo_idx ON acciones_puntos(tipo_esfuerzo);
CREATE INDEX IF NOT EXISTS acciones_puntos_frecuencia_limite_idx ON acciones_puntos(frecuencia_limite);
CREATE INDEX IF NOT EXISTS acciones_puntos_activo_idx ON acciones_puntos(activo);
SQL

echo "== 3. Controlador admin para actividades de puntos =="
mkdir -p apps/laravel/app/Http/Controllers/Api/Admin

cat > apps/laravel/app/Http/Controllers/Api/Admin/PointActionAdminController.php <<'PHP'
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
PHP

echo "== 4. Controlador admin de catálogo con creación completa =="
cat > apps/laravel/app/Http/Controllers/Api/Admin/CatalogAdminController.php <<'PHP'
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
PHP

echo "== 5. Actualizando rutas API admin =="
python3 - <<'PY'
from pathlib import Path

p = Path("apps/laravel/routes/api.php")
txt = p.read_text()

use_line = "use App\\Http\\Controllers\\Api\\Admin\\PointActionAdminController;\n"
if use_line not in txt:
    anchor = "use App\\Http\\Controllers\\Api\\Admin\\FraudeController;\n"
    txt = txt.replace(anchor, anchor + use_line)

old = """    Route::apiResource('catalog', CatalogAdminController::class)
        ->parameters(['catalog' => 'beneficio']);
    Route::post('/catalog/{beneficio}/vouchers', [CatalogAdminController::class, 'cargarVouchers']);
"""

new = """    Route::get('/catalog/options', [CatalogAdminController::class, 'options']);
    Route::post('/catalog/categorias', [CatalogAdminController::class, 'storeCategoria']);
    Route::post('/catalog/marcas', [CatalogAdminController::class, 'storeMarca']);

    Route::apiResource('catalog', CatalogAdminController::class)
        ->parameters(['catalog' => 'beneficio']);
    Route::post('/catalog/{beneficio}/vouchers', [CatalogAdminController::class, 'cargarVouchers']);

    Route::apiResource('acciones-puntos', PointActionAdminController::class)
        ->parameters(['acciones-puntos' => 'acciones_punto']);
"""

if "PointActionAdminController::class" not in txt:
    if old not in txt:
        raise SystemExit("No encontré el bloque apiResource('catalog') en routes/api.php")
    txt = txt.replace(old, new)
else:
    print("Rutas de acciones-puntos ya existen; no duplico.")

p.write_text(txt)
PY

echo "== 6. Página React Admin: Catálogo con formulario =="
cat > apps/react/src/pages/admin/CatalogoAdmin.tsx <<'TSX'
import { FormEvent, useEffect, useMemo, useState } from 'react';
import api from '../../services/api';

type Option = { id: number; nombre: string; slug?: string; activo?: boolean; grupo_catalogo?: string | null };

type Beneficio = {
  id: number;
  nombre: string;
  subtitulo?: string | null;
  descripcion?: string | null;
  puntos_requeridos: number;
  stock: number;
  stock_ilimitado: boolean;
  activo: boolean;
  destacado?: boolean;
  tipo: 'digital' | 'fisico';
  modo_canje: 'puntos' | 'mixto';
  categoria_id?: number;
  marca_id?: number;
  categoria?: Option;
  marca?: Option;
  es_recompensa_universidad?: boolean;
  tipo_recompensa_universidad?: string | null;
  campus?: string | null;
  prioridad_geo?: number;
  etiquetas?: string[] | null;
};

const inicial = {
  categoria_id: '',
  marca_id: '',
  nombre: '',
  subtitulo: '',
  descripcion: '',
  imagen_url: '',
  tipo: 'digital',
  modo_canje: 'puntos',
  puntos_requeridos: 0,
  precio_efectivo_complemento: 0,
  stock: 0,
  stock_ilimitado: false,
  vigencia_inicio: '',
  vigencia_fin: '',
  activo: true,
  destacado: false,
  etiquetas: '',
  es_recompensa_universidad: false,
  tipo_recompensa_universidad: '',
  campus: '',
  prioridad_geo: 50,
};

export default function CatalogoAdmin() {
  const [beneficios, setBeneficios] = useState<Beneficio[]>([]);
  const [categorias, setCategorias] = useState<Option[]>([]);
  const [marcas, setMarcas] = useState<Option[]>([]);
  const [grupos, setGrupos] = useState<Record<string, string>>({});
  const [tiposRecompensa, setTiposRecompensa] = useState<Record<string, string>>({});
  const [editando, setEditando] = useState<Beneficio | null>(null);
  const [form, setForm] = useState<any>(inicial);
  const [q, setQ] = useState('');
  const [soloBajoStock, setSoloBajoStock] = useState(false);
  const [guardando, setGuardando] = useState(false);
  const [mensaje, setMensaje] = useState('');

  const [nuevaCategoria, setNuevaCategoria] = useState({ nombre: '', grupo_catalogo: 'alimentacion' });
  const [nuevaMarca, setNuevaMarca] = useState({ nombre: '' });

  function cargarOpciones() {
    return api.get('/admin/catalog/options').then(({ data }) => {
      setCategorias(data.categorias ?? []);
      setMarcas(data.marcas ?? []);
      setGrupos(data.grupos_catalogo ?? {});
      setTiposRecompensa(data.tipos_recompensa_universidad ?? {});
    });
  }

  function cargar() {
    const params = new URLSearchParams();
    if (q.trim()) params.set('q', q.trim());
    if (soloBajoStock) params.set('solo_bajo_stock', '1');

    api.get(`/admin/catalog?${params.toString()}`).then(({ data }) => {
      setBeneficios(data.data ?? []);
    });
  }

  useEffect(() => {
    cargarOpciones();
    cargar();
  }, []);

  useEffect(() => {
    const t = setTimeout(cargar, 250);
    return () => clearTimeout(t);
  }, [q, soloBajoStock]);

  const categoriasActivas = useMemo(() => categorias.filter((c) => c.activo !== false), [categorias]);
  const marcasActivas = useMemo(() => marcas.filter((m) => m.activo !== false), [marcas]);

  function limpiar() {
    setEditando(null);
    setForm(inicial);
    setMensaje('');
  }

  function editar(b: Beneficio) {
    setEditando(b);
    setForm({
      categoria_id: String(b.categoria_id ?? b.categoria?.id ?? ''),
      marca_id: String(b.marca_id ?? b.marca?.id ?? ''),
      nombre: b.nombre ?? '',
      subtitulo: b.subtitulo ?? '',
      descripcion: b.descripcion ?? '',
      imagen_url: '',
      tipo: b.tipo ?? 'digital',
      modo_canje: b.modo_canje ?? 'puntos',
      puntos_requeridos: b.puntos_requeridos ?? 0,
      precio_efectivo_complemento: 0,
      stock: b.stock ?? 0,
      stock_ilimitado: !!b.stock_ilimitado,
      vigencia_inicio: '',
      vigencia_fin: '',
      activo: b.activo !== false,
      destacado: !!b.destacado,
      etiquetas: Array.isArray(b.etiquetas) ? b.etiquetas.join(', ') : '',
      es_recompensa_universidad: !!b.es_recompensa_universidad,
      tipo_recompensa_universidad: b.tipo_recompensa_universidad ?? '',
      campus: b.campus ?? '',
      prioridad_geo: b.prioridad_geo ?? 50,
    });
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  async function guardar(e: FormEvent) {
    e.preventDefault();
    setGuardando(true);
    setMensaje('');

    const payload = {
      ...form,
      categoria_id: Number(form.categoria_id),
      marca_id: Number(form.marca_id),
      puntos_requeridos: Number(form.puntos_requeridos),
      precio_efectivo_complemento: Number(form.precio_efectivo_complemento || 0),
      stock: Number(form.stock || 0),
      prioridad_geo: Number(form.prioridad_geo || 50),
      etiquetas: String(form.etiquetas || '')
        .split(',')
        .map((x) => x.trim())
        .filter(Boolean),
      subtitulo: form.subtitulo || null,
      descripcion: form.descripcion || null,
      imagen_url: form.imagen_url || null,
      vigencia_inicio: form.vigencia_inicio || null,
      vigencia_fin: form.vigencia_fin || null,
      tipo_recompensa_universidad: form.es_recompensa_universidad ? form.tipo_recompensa_universidad || null : null,
      campus: form.campus || null,
    };

    try {
      if (editando) {
        await api.patch(`/admin/catalog/${editando.id}`, payload);
        setMensaje('Beneficio actualizado.');
      } else {
        await api.post('/admin/catalog', payload);
        setMensaje('Beneficio creado.');
      }
      limpiar();
      await cargar();
    } catch (error: any) {
      setMensaje(error?.response?.data?.message || 'No se pudo guardar el beneficio.');
    } finally {
      setGuardando(false);
    }
  }

  async function alternarActivo(b: Beneficio) {
    await api.patch(`/admin/catalog/${b.id}`, { activo: !b.activo });
    cargar();
  }

  async function crearCategoriaRapida() {
    if (!nuevaCategoria.nombre.trim()) return;
    await api.post('/admin/catalog/categorias', nuevaCategoria);
    setNuevaCategoria({ nombre: '', grupo_catalogo: 'alimentacion' });
    await cargarOpciones();
  }

  async function crearMarcaRapida() {
    if (!nuevaMarca.nombre.trim()) return;
    await api.post('/admin/catalog/marcas', nuevaMarca);
    setNuevaMarca({ nombre: '' });
    await cargarOpciones();
  }

  return (
    <div>
      <header style={styles.pageHeader}>
        <div>
          <p style={styles.eyebrow}>Administración</p>
          <h1 style={styles.title}>Catálogo de beneficios</h1>
          <p style={styles.subtitle}>Crea beneficios por categoría, campus, proveedor, stock y modalidad de canje.</p>
        </div>
      </header>

      <section style={styles.card}>
        <h2 style={styles.cardTitle}>{editando ? 'Editar beneficio' : 'Nuevo beneficio'}</h2>

        <div style={styles.quickGrid}>
          <div style={styles.quickBox}>
            <strong>Categoría rápida</strong>
            <div style={styles.inline}>
              <input style={styles.input} placeholder="Ej. Alimentación saludable" value={nuevaCategoria.nombre} onChange={(e) => setNuevaCategoria({ ...nuevaCategoria, nombre: e.target.value })} />
              <select style={styles.input} value={nuevaCategoria.grupo_catalogo} onChange={(e) => setNuevaCategoria({ ...nuevaCategoria, grupo_catalogo: e.target.value })}>
                {Object.entries(grupos).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
              <button type="button" style={styles.secondaryButton} onClick={crearCategoriaRapida}>Crear</button>
            </div>
          </div>

          <div style={styles.quickBox}>
            <strong>Proveedor rápido</strong>
            <div style={styles.inline}>
              <input style={styles.input} placeholder="Ej. Comedor UPeU" value={nuevaMarca.nombre} onChange={(e) => setNuevaMarca({ nombre: e.target.value })} />
              <button type="button" style={styles.secondaryButton} onClick={crearMarcaRapida}>Crear</button>
            </div>
          </div>
        </div>

        <form onSubmit={guardar} style={styles.form}>
          <label style={styles.label}>Categoría</label>
          <select style={styles.input} required value={form.categoria_id} onChange={(e) => setForm({ ...form, categoria_id: e.target.value })}>
            <option value="">Seleccionar</option>
            {categoriasActivas.map((c) => <option key={c.id} value={c.id}>{c.nombre}</option>)}
          </select>

          <label style={styles.label}>Proveedor / marca</label>
          <select style={styles.input} required value={form.marca_id} onChange={(e) => setForm({ ...form, marca_id: e.target.value })}>
            <option value="">Seleccionar</option>
            {marcasActivas.map((m) => <option key={m.id} value={m.id}>{m.nombre}</option>)}
          </select>

          <label style={styles.label}>Nombre</label>
          <input style={styles.input} required value={form.nombre} onChange={(e) => setForm({ ...form, nombre: e.target.value })} />

          <label style={styles.label}>Subtítulo</label>
          <input style={styles.input} value={form.subtitulo} onChange={(e) => setForm({ ...form, subtitulo: e.target.value })} />

          <label style={styles.label}>Puntos requeridos</label>
          <input style={styles.input} type="number" min={0} value={form.puntos_requeridos} onChange={(e) => setForm({ ...form, puntos_requeridos: e.target.value })} />

          <label style={styles.label}>Stock</label>
          <input style={styles.input} type="number" min={0} disabled={form.stock_ilimitado} value={form.stock} onChange={(e) => setForm({ ...form, stock: e.target.value })} />

          <label style={styles.check}>
            <input type="checkbox" checked={form.stock_ilimitado} onChange={(e) => setForm({ ...form, stock_ilimitado: e.target.checked })} />
            Stock ilimitado
          </label>

          <label style={styles.label}>Tipo</label>
          <select style={styles.input} value={form.tipo} onChange={(e) => setForm({ ...form, tipo: e.target.value })}>
            <option value="digital">Digital</option>
            <option value="fisico">Físico</option>
          </select>

          <label style={styles.label}>Modo de canje</label>
          <select style={styles.input} value={form.modo_canje} onChange={(e) => setForm({ ...form, modo_canje: e.target.value })}>
            <option value="puntos">Solo puntos</option>
            <option value="mixto">Puntos + efectivo</option>
          </select>

          <label style={styles.label}>Campus</label>
          <select style={styles.input} value={form.campus} onChange={(e) => setForm({ ...form, campus: e.target.value })}>
            <option value="">Todos</option>
            <option value="lima">Lima</option>
            <option value="juliaca">Juliaca</option>
            <option value="tarapoto">Tarapoto</option>
          </select>

          <label style={styles.label}>Prioridad geográfica</label>
          <input style={styles.input} type="number" min={0} max={100} value={form.prioridad_geo} onChange={(e) => setForm({ ...form, prioridad_geo: e.target.value })} />

          <label style={styles.check}>
            <input type="checkbox" checked={form.es_recompensa_universidad} onChange={(e) => setForm({ ...form, es_recompensa_universidad: e.target.checked })} />
            Es recompensa interna UPeU
          </label>

          <label style={styles.label}>Tipo de recompensa UPeU</label>
          <select style={styles.input} disabled={!form.es_recompensa_universidad} value={form.tipo_recompensa_universidad} onChange={(e) => setForm({ ...form, tipo_recompensa_universidad: e.target.value })}>
            <option value="">No aplica</option>
            {Object.entries(tiposRecompensa).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </select>

          <label style={styles.label}>Etiquetas</label>
          <input style={styles.input} placeholder="cerca, comedor, saludable" value={form.etiquetas} onChange={(e) => setForm({ ...form, etiquetas: e.target.value })} />

          <label style={styles.label}>Descripción</label>
          <textarea style={{ ...styles.input, minHeight: 90 }} value={form.descripcion} onChange={(e) => setForm({ ...form, descripcion: e.target.value })} />

          <div style={styles.actions}>
            <label style={styles.check}><input type="checkbox" checked={form.destacado} onChange={(e) => setForm({ ...form, destacado: e.target.checked })} /> Destacado</label>
            <label style={styles.check}><input type="checkbox" checked={form.activo} onChange={(e) => setForm({ ...form, activo: e.target.checked })} /> Activo</label>
            <button disabled={guardando} style={styles.primaryButton}>{guardando ? 'Guardando...' : editando ? 'Actualizar' : 'Crear beneficio'}</button>
            {editando && <button type="button" style={styles.secondaryButton} onClick={limpiar}>Cancelar edición</button>}
          </div>
        </form>

        {mensaje && <p style={styles.message}>{mensaje}</p>}
      </section>

      <section style={styles.card}>
        <div style={styles.toolbar}>
          <h2 style={styles.cardTitle}>Beneficios registrados</h2>
          <div style={styles.inline}>
            <input style={styles.input} placeholder="Buscar beneficio..." value={q} onChange={(e) => setQ(e.target.value)} />
            <label style={styles.check}><input type="checkbox" checked={soloBajoStock} onChange={(e) => setSoloBajoStock(e.target.checked)} /> Bajo stock</label>
          </div>
        </div>

        <div style={{ overflowX: 'auto' }}>
          <table style={styles.table}>
            <thead>
              <tr>
                <th style={styles.th}>Beneficio</th>
                <th style={styles.th}>Categoría</th>
                <th style={styles.th}>Proveedor</th>
                <th style={styles.th}>Puntos</th>
                <th style={styles.th}>Stock</th>
                <th style={styles.th}>Estado</th>
                <th style={styles.th}>Acciones</th>
              </tr>
            </thead>
            <tbody>
              {beneficios.map((b) => (
                <tr key={b.id}>
                  <td style={styles.td}>
                    <strong>{b.nombre}</strong>
                    <div style={styles.muted}>{b.subtitulo}</div>
                  </td>
                  <td style={styles.td}>{b.categoria?.nombre}</td>
                  <td style={styles.td}>{b.marca?.nombre}</td>
                  <td style={styles.td}>{Number(b.puntos_requeridos || 0).toLocaleString('es-PE')}</td>
                  <td style={styles.td}>{b.stock_ilimitado ? 'Ilimitado' : b.stock}</td>
                  <td style={styles.td}>
                    <button onClick={() => alternarActivo(b)} style={{ ...styles.badge, ...(b.activo ? styles.ok : styles.off) }}>
                      {b.activo ? 'Activo' : 'Inactivo'}
                    </button>
                  </td>
                  <td style={styles.td}>
                    <button style={styles.secondaryButton} onClick={() => editar(b)}>Editar</button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
}

const styles: Record<string, React.CSSProperties> = {
  pageHeader: { background: '#fff', border: '1px solid #E2E8F0', borderRadius: 14, padding: 16, marginBottom: 18 },
  eyebrow: { margin: 0, fontSize: 11, textTransform: 'uppercase', letterSpacing: '.06em', color: '#64748B', fontWeight: 700 },
  title: { margin: '4px 0', fontSize: 24, color: '#1E293B' },
  subtitle: { margin: 0, color: '#64748B', fontSize: 13 },
  card: { background: '#fff', border: '1px solid #E2E8F0', borderRadius: 14, padding: 16, marginBottom: 18, boxShadow: '0 2px 10px rgba(15,23,42,.06)' },
  cardTitle: { margin: '0 0 12px', fontSize: 18, color: '#1E293B' },
  form: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: 12 },
  label: { fontSize: 11, textTransform: 'uppercase', color: '#64748B', fontWeight: 700 },
  input: { height: 36, border: '1px solid #CBD5E1', borderRadius: 10, padding: '0 10px', fontSize: 13, minWidth: 0 },
  check: { display: 'flex', alignItems: 'center', gap: 6, fontSize: 13, color: '#334155' },
  actions: { gridColumn: '1 / -1', display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' },
  primaryButton: { background: '#1E3A8A', color: '#fff', border: 'none', borderRadius: 10, height: 36, padding: '0 14px', fontWeight: 700, cursor: 'pointer' },
  secondaryButton: { background: '#fff', color: '#1E3A8A', border: '1px solid #CBD5E1', borderRadius: 10, height: 34, padding: '0 12px', fontWeight: 600, cursor: 'pointer' },
  quickGrid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(280px, 1fr))', gap: 12, marginBottom: 16 },
  quickBox: { border: '1px dashed #CBD5E1', borderRadius: 12, padding: 12 },
  inline: { display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' },
  toolbar: { display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 12, flexWrap: 'wrap' },
  table: { width: '100%', borderCollapse: 'collapse' },
  th: { textAlign: 'left', padding: '10px 12px', fontSize: 11, textTransform: 'uppercase', color: '#64748B', borderBottom: '1px solid #E2E8F0' },
  td: { padding: '10px 12px', borderBottom: '1px solid #EEF2F7', fontSize: 13, verticalAlign: 'top' },
  muted: { color: '#64748B', fontSize: 12, marginTop: 2 },
  badge: { border: 'none', borderRadius: 999, padding: '5px 10px', fontSize: 12, fontWeight: 700, cursor: 'pointer' },
  ok: { background: '#D1FAE5', color: '#047857' },
  off: { background: '#FEE2E2', color: '#B91C1C' },
  message: { marginTop: 12, color: '#1E3A8A', fontWeight: 700 },
};
TSX

echo "== 7. Página React Admin: Actividades que dan puntos =="
cat > apps/react/src/pages/admin/ActividadesPuntosAdmin.tsx <<'TSX'
import { FormEvent, useEffect, useState } from 'react';
import api from '../../services/api';

type Accion = {
  id: number;
  codigo: string;
  nombre: string;
  descripcion?: string | null;
  tipo_esfuerzo: string;
  puntos_base: number;
  frecuencia_limite: string;
  max_por_periodo: number;
  requiere_validacion: boolean;
  activo: boolean;
};

const inicial = {
  codigo: '',
  nombre: '',
  descripcion: '',
  tipo_esfuerzo: 'app',
  puntos_base: 10,
  frecuencia_limite: 'daily',
  max_por_periodo: 1,
  requiere_validacion: false,
  activo: true,
};

const tipos: Record<string, string> = {
  app: 'Exploración y uso de la app',
  academico: 'Actividad institucional y académica',
  bienestar: 'Hábitos saludables',
  sostenibilidad: 'Campus verde / reciclaje',
  comunidad: 'Voluntariado y responsabilidad social',
};

const frecuencias: Record<string, string> = {
  once: 'Una sola vez',
  daily: 'Diario',
  weekly: 'Semanal',
  monthly: 'Mensual',
  semester: 'Semestral',
  none: 'Sin periodo fijo',
};

export default function ActividadesPuntosAdmin() {
  const [acciones, setAcciones] = useState<Accion[]>([]);
  const [form, setForm] = useState<any>(inicial);
  const [editando, setEditando] = useState<Accion | null>(null);
  const [mensaje, setMensaje] = useState('');
  const [guardando, setGuardando] = useState(false);
  const [filtro, setFiltro] = useState('');

  function cargar() {
    const qs = filtro ? `?tipo_esfuerzo=${filtro}` : '';
    api.get(`/admin/acciones-puntos${qs}`).then(({ data }) => setAcciones(data.data ?? []));
  }

  useEffect(cargar, [filtro]);

  function limpiar() {
    setEditando(null);
    setForm(inicial);
    setMensaje('');
  }

  function editar(a: Accion) {
    setEditando(a);
    setForm({
      codigo: a.codigo,
      nombre: a.nombre,
      descripcion: a.descripcion ?? '',
      tipo_esfuerzo: a.tipo_esfuerzo,
      puntos_base: a.puntos_base,
      frecuencia_limite: a.frecuencia_limite,
      max_por_periodo: a.max_por_periodo,
      requiere_validacion: !!a.requiere_validacion,
      activo: !!a.activo,
    });
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  async function guardar(e: FormEvent) {
    e.preventDefault();
    setGuardando(true);
    setMensaje('');

    const payload = {
      ...form,
      codigo: String(form.codigo).trim().toLowerCase(),
      puntos_base: Number(form.puntos_base || 0),
      max_por_periodo: Number(form.max_por_periodo || 1),
      descripcion: form.descripcion || null,
    };

    try {
      if (editando) {
        await api.patch(`/admin/acciones-puntos/${editando.id}`, payload);
        setMensaje('Actividad actualizada.');
      } else {
        await api.post('/admin/acciones-puntos', payload);
        setMensaje('Actividad creada.');
      }
      limpiar();
      cargar();
    } catch (error: any) {
      setMensaje(error?.response?.data?.message || 'No se pudo guardar la actividad.');
    } finally {
      setGuardando(false);
    }
  }

  async function alternar(a: Accion) {
    await api.patch(`/admin/acciones-puntos/${a.id}`, { ...a, activo: !a.activo });
    cargar();
  }

  return (
    <div>
      <header style={styles.pageHeader}>
        <div>
          <p style={styles.eyebrow}>Gamificación</p>
          <h1 style={styles.title}>Actividades que otorgan puntos</h1>
          <p style={styles.subtitle}>Configura cómo los estudiantes ganan puntos por uso de app, eventos, biblioteca, voluntariado, bienestar y reciclaje.</p>
        </div>
      </header>

      <section style={styles.card}>
        <h2 style={styles.cardTitle}>{editando ? 'Editar actividad' : 'Nueva actividad'}</h2>

        <form onSubmit={guardar} style={styles.form}>
          <label style={styles.label}>Código técnico</label>
          <input style={styles.input} required placeholder="checkin_diario" value={form.codigo} onChange={(e) => setForm({ ...form, codigo: e.target.value })} />

          <label style={styles.label}>Nombre visible</label>
          <input style={styles.input} required placeholder="Check-in diario" value={form.nombre} onChange={(e) => setForm({ ...form, nombre: e.target.value })} />

          <label style={styles.label}>Tipo de esfuerzo</label>
          <select style={styles.input} value={form.tipo_esfuerzo} onChange={(e) => setForm({ ...form, tipo_esfuerzo: e.target.value })}>
            {Object.entries(tipos).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </select>

          <label style={styles.label}>Puntos base</label>
          <input style={styles.input} type="number" min={0} value={form.puntos_base} onChange={(e) => setForm({ ...form, puntos_base: e.target.value })} />

          <label style={styles.label}>Frecuencia límite</label>
          <select style={styles.input} value={form.frecuencia_limite} onChange={(e) => setForm({ ...form, frecuencia_limite: e.target.value })}>
            {Object.entries(frecuencias).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </select>

          <label style={styles.label}>Máximo por periodo</label>
          <input style={styles.input} type="number" min={1} value={form.max_por_periodo} onChange={(e) => setForm({ ...form, max_por_periodo: e.target.value })} />

          <label style={styles.check}>
            <input type="checkbox" checked={form.requiere_validacion} onChange={(e) => setForm({ ...form, requiere_validacion: e.target.checked })} />
            Requiere validación manual
          </label>

          <label style={styles.check}>
            <input type="checkbox" checked={form.activo} onChange={(e) => setForm({ ...form, activo: e.target.checked })} />
            Activo
          </label>

          <label style={styles.label}>Descripción</label>
          <textarea style={{ ...styles.input, minHeight: 90 }} value={form.descripcion} onChange={(e) => setForm({ ...form, descripcion: e.target.value })} />

          <div style={styles.actions}>
            <button disabled={guardando} style={styles.primaryButton}>{guardando ? 'Guardando...' : editando ? 'Actualizar actividad' : 'Crear actividad'}</button>
            {editando && <button type="button" style={styles.secondaryButton} onClick={limpiar}>Cancelar edición</button>}
          </div>
        </form>

        {mensaje && <p style={styles.message}>{mensaje}</p>}
      </section>

      <section style={styles.card}>
        <div style={styles.toolbar}>
          <h2 style={styles.cardTitle}>Actividades registradas</h2>
          <select style={styles.input} value={filtro} onChange={(e) => setFiltro(e.target.value)}>
            <option value="">Todos los tipos</option>
            {Object.entries(tipos).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </select>
        </div>

        <div style={{ overflowX: 'auto' }}>
          <table style={styles.table}>
            <thead>
              <tr>
                <th style={styles.th}>Actividad</th>
                <th style={styles.th}>Código</th>
                <th style={styles.th}>Tipo</th>
                <th style={styles.th}>Puntos</th>
                <th style={styles.th}>Frecuencia</th>
                <th style={styles.th}>Máx.</th>
                <th style={styles.th}>Validación</th>
                <th style={styles.th}>Estado</th>
                <th style={styles.th}>Acciones</th>
              </tr>
            </thead>
            <tbody>
              {acciones.map((a) => (
                <tr key={a.id}>
                  <td style={styles.td}>
                    <strong>{a.nombre}</strong>
                    <div style={styles.muted}>{a.descripcion}</div>
                  </td>
                  <td style={styles.td}><code>{a.codigo}</code></td>
                  <td style={styles.td}>{tipos[a.tipo_esfuerzo] ?? a.tipo_esfuerzo}</td>
                  <td style={styles.td}>{a.puntos_base}</td>
                  <td style={styles.td}>{frecuencias[a.frecuencia_limite] ?? a.frecuencia_limite}</td>
                  <td style={styles.td}>{a.max_por_periodo}</td>
                  <td style={styles.td}>{a.requiere_validacion ? 'Sí' : 'No'}</td>
                  <td style={styles.td}>
                    <button onClick={() => alternar(a)} style={{ ...styles.badge, ...(a.activo ? styles.ok : styles.off) }}>
                      {a.activo ? 'Activa' : 'Inactiva'}
                    </button>
                  </td>
                  <td style={styles.td}>
                    <button style={styles.secondaryButton} onClick={() => editar(a)}>Editar</button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
}

const styles: Record<string, React.CSSProperties> = {
  pageHeader: { background: '#fff', border: '1px solid #E2E8F0', borderRadius: 14, padding: 16, marginBottom: 18 },
  eyebrow: { margin: 0, fontSize: 11, textTransform: 'uppercase', letterSpacing: '.06em', color: '#64748B', fontWeight: 700 },
  title: { margin: '4px 0', fontSize: 24, color: '#1E293B' },
  subtitle: { margin: 0, color: '#64748B', fontSize: 13 },
  card: { background: '#fff', border: '1px solid #E2E8F0', borderRadius: 14, padding: 16, marginBottom: 18, boxShadow: '0 2px 10px rgba(15,23,42,.06)' },
  cardTitle: { margin: '0 0 12px', fontSize: 18, color: '#1E293B' },
  form: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: 12 },
  label: { fontSize: 11, textTransform: 'uppercase', color: '#64748B', fontWeight: 700 },
  input: { height: 36, border: '1px solid #CBD5E1', borderRadius: 10, padding: '0 10px', fontSize: 13, minWidth: 0 },
  check: { display: 'flex', alignItems: 'center', gap: 6, fontSize: 13, color: '#334155' },
  actions: { gridColumn: '1 / -1', display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' },
  primaryButton: { background: '#1E3A8A', color: '#fff', border: 'none', borderRadius: 10, height: 36, padding: '0 14px', fontWeight: 700, cursor: 'pointer' },
  secondaryButton: { background: '#fff', color: '#1E3A8A', border: '1px solid #CBD5E1', borderRadius: 10, height: 34, padding: '0 12px', fontWeight: 600, cursor: 'pointer' },
  toolbar: { display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 12, flexWrap: 'wrap' },
  table: { width: '100%', borderCollapse: 'collapse' },
  th: { textAlign: 'left', padding: '10px 12px', fontSize: 11, textTransform: 'uppercase', color: '#64748B', borderBottom: '1px solid #E2E8F0' },
  td: { padding: '10px 12px', borderBottom: '1px solid #EEF2F7', fontSize: 13, verticalAlign: 'top' },
  muted: { color: '#64748B', fontSize: 12, marginTop: 2 },
  badge: { border: 'none', borderRadius: 999, padding: '5px 10px', fontSize: 12, fontWeight: 700, cursor: 'pointer' },
  ok: { background: '#D1FAE5', color: '#047857' },
  off: { background: '#FEE2E2', color: '#B91C1C' },
  message: { marginTop: 12, color: '#1E3A8A', fontWeight: 700 },
};
TSX

echo "== 8. Registrando ruta React /admin/actividades =="
python3 - <<'PY'
from pathlib import Path

p = Path("apps/react/src/App.tsx")
txt = p.read_text()

import_line = "import ActividadesPuntosAdmin from './pages/admin/ActividadesPuntosAdmin';\n"
if import_line not in txt:
    txt = txt.replace("import ReglasAdmin from './pages/admin/ReglasAdmin';\n", "import ReglasAdmin from './pages/admin/ReglasAdmin';\n" + import_line)

route_line = '              <Route path="actividades" element={<ActividadesPuntosAdmin />} />\n'
if route_line not in txt:
    txt = txt.replace('              <Route path="reglas" element={<ReglasAdmin />} />\n', '              <Route path="reglas" element={<ReglasAdmin />} />\n' + route_line)

p.write_text(txt)
PY

echo "== 9. Agregando opción al menú admin =="
python3 - <<'PY'
from pathlib import Path

p = Path("apps/react/src/components/layout/LayoutAdmin.tsx")
txt = p.read_text()

item = "  { to: '/admin/actividades', label: 'Actividades de puntos' },\n"
if item not in txt:
    txt = txt.replace("  { to: '/admin/reglas', label: 'Reglas de acumulación' },\n", "  { to: '/admin/reglas', label: 'Reglas de acumulación' },\n" + item)

p.write_text(txt)
PY

echo "== 10. Validando PHP =="
docker compose exec -T laravel php -l app/Http/Controllers/Api/Admin/CatalogAdminController.php
docker compose exec -T laravel php -l app/Http/Controllers/Api/Admin/PointActionAdminController.php
docker compose exec -T laravel php artisan route:clear
docker compose exec -T laravel php artisan optimize:clear

echo "== 11. Build React =="
docker compose exec -T react sh -lc 'npm run build' || {
  echo "Build dentro del contenedor falló. Intentando build mediante docker compose build react."
  docker compose build react
}

echo "== 12. Reiniciando servicios =="
docker compose restart laravel proxy react

echo "== 13. Verificación rápida de endpoints =="
curl -i http://localhost:${PROXY_PORT:-39080}/api/health || true

echo ""
echo "LISTO."
echo "Rutas nuevas:"
echo "  Web: /admin/catalogo"
echo "  Web: /admin/actividades"
echo "  API: /api/admin/catalog/options"
echo "  API: /api/admin/acciones-puntos"
echo ""
echo "Backup de archivos: backups/admin_catalog_points_${STAMP}"
echo "No se borró data ni volúmenes."
