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
