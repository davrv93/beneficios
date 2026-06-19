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
