import { useEffect, useState } from 'react';
import api from '../../services/api';

interface Progreso { nivel_actual: string; siguiente_nivel?: string; es_nivel_maximo: boolean; puntos_actuales: number; puntos_para_siguiente: number; porcentaje_progreso: number; }
interface Mision { id: number; nombre: string; descripcion: string; meta_valor: number; puntos_recompensa: number; progreso_actual: number; completada: boolean; porcentaje: number; }
interface Accion { id: number; codigo: string; nombre: string; descripcion: string; tipo_esfuerzo: string; puntos_base: number; frecuencia_limite: string; requiere_validacion: boolean; }

export default function Logros() {
  const [progreso, setProgreso] = useState<Progreso | null>(null);
  const [misiones, setMisiones] = useState<Mision[]>([]);
  const [acciones, setAcciones] = useState<Accion[]>([]);
  const [mensaje, setMensaje] = useState('');

  function cargar() {
    api.get('/gamification/nivel').then(({ data }) => setProgreso(data));
    api.get('/gamification/misiones').then(({ data }) => setMisiones(data));
    api.get('/points/actions').then(({ data }) => setAcciones(data.items ?? []));
  }

  useEffect(() => { cargar(); }, []);

  async function reclamar(codigo: string) {
    setMensaje('Procesando acción...');
    try {
      const { data } = codigo === 'checkin_diario'
        ? await api.post('/points/check-in')
        : await api.post('/points/claim', { codigo });
      setMensaje(data.message || 'Acción registrada.');
      cargar();
    } catch (err: any) {
      setMensaje(err?.response?.data?.message || 'No se pudo registrar la acción.');
    }
  }

  return (
    <div>
      <header style={{ marginBottom: '1.6rem' }}>
        <span style={estilos.eyebrow}>Sistema de puntos</span>
        <h1 style={{ fontSize: '2rem', marginBottom: '.35rem' }}>Tu nivel, misiones y hábitos</h1>
        <p style={estilos.subtitulo}>Gana puntos por uso de la app, actividades institucionales, voluntariado, bienestar y campus verde.</p>
      </header>

      {mensaje && <div style={estilos.mensaje}>{mensaje}</div>}

      {progreso && (
        <section style={estilos.nivelBox}>
          <div style={estilos.nivelTitulo}>{progreso.nivel_actual}</div>
          {!progreso.es_nivel_maximo ? (
            <>
              <div style={estilos.barraFondo}><div style={{ ...estilos.barraRelleno, width: `${progreso.porcentaje_progreso}%` }} /></div>
              <p style={estilos.nivelTexto}>{progreso.puntos_para_siguiente.toLocaleString('es-PE')} puntos para llegar a <strong>{progreso.siguiente_nivel}</strong></p>
            </>
          ) : <p style={estilos.nivelTexto}>Has alcanzado el nivel máximo.</p>}
        </section>
      )}

      <section style={{ marginTop: '2rem' }}>
        <span style={estilos.eyebrow}>Acciones rápidas</span>
        <h3 style={{ margin: '.2rem 0 1rem' }}>Formas de ganar puntos</h3>
        <div style={estilos.grid} className="tema-grid">
          {acciones.map((a) => (
            <article key={a.id} style={estilos.tarjeta} className="superficie-tema">
              <div style={estilos.tipo}>{a.tipo_esfuerzo.replace('_', ' ')}</div>
              <h4 style={{ margin: '0 0 0.35rem' }}>{a.nombre}</h4>
              <p style={estilos.descripcion}>{a.descripcion}</p>
              <div style={estilos.misionFooter}>
                <span>{a.frecuencia_limite}{a.requiere_validacion ? ' · validación' : ''}</span>
                <span style={estilos.recompensa}>+{a.puntos_base} pts</span>
              </div>
              <button style={estilos.btnAccion} type="button" onClick={() => reclamar(a.codigo)}>
                {a.codigo === 'checkin_diario' ? 'Hacer check-in' : 'Registrar'}
              </button>
            </article>
          ))}
        </div>
      </section>

      <h3 style={{ margin: '2rem 0 1rem' }}>Misiones activas</h3>
      <div style={estilos.grid} className="tema-grid">
        {misiones.map((m) => (
          <div key={m.id} style={estilos.tarjeta} className="superficie-tema">
            <h4 style={{ margin: '0 0 0.4rem' }}>{m.nombre}</h4>
            <p style={estilos.descripcion}>{m.descripcion}</p>
            <div style={estilos.barraFondoChica}><div style={{ ...estilos.barraRellenoChica, width: `${m.porcentaje}%` }} /></div>
            <div style={estilos.misionFooter}><span>{m.progreso_actual}/{m.meta_valor}</span><span style={estilos.recompensa}>+{m.puntos_recompensa} pts</span></div>
          </div>
        ))}
        {misiones.length === 0 && <p>No hay misiones activas en este momento.</p>}
      </div>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  eyebrow: { fontSize: '0.72rem', letterSpacing: '0.08em', textTransform: 'uppercase', color: 'var(--verde-600)', fontWeight: 800 },
  subtitulo: { color: 'var(--tierra-700)', margin: 0, maxWidth: 760 },
  mensaje: { background: '#ecfdf5', color: 'var(--verde-600)', border: '1px solid #bbf7d0', borderRadius: 'var(--radius-sm)', padding: '.8rem 1rem', marginBottom: '1rem', fontWeight: 700 },
  nivelBox: { background: 'linear-gradient(135deg, var(--oro-500), #DFC069)', borderRadius: 'var(--radius-lg)', padding: '2rem', color: '#fff' },
  nivelTitulo: { fontFamily: 'var(--font-display)', fontSize: '2rem', marginBottom: '1rem' },
  barraFondo: { background: 'rgba(255,255,255,0.35)', borderRadius: 999, height: 12, overflow: 'hidden' },
  barraRelleno: { background: '#fff', height: '100%', borderRadius: 999, transition: 'width 0.4s ease' },
  nivelTexto: { marginTop: '0.8rem', fontSize: '0.9rem' },
  grid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: '1.2rem' },
  tarjeta: { padding: '1.3rem' },
  tipo: { fontSize: '.68rem', textTransform: 'uppercase', color: 'var(--verde-600)', fontWeight: 800, marginBottom: '.45rem' },
  descripcion: { fontSize: '0.82rem', color: 'var(--tierra-700)', minHeight: 40 },
  barraFondoChica: { background: 'var(--crema-300)', borderRadius: 999, height: 8, overflow: 'hidden', margin: '0.8rem 0' },
  barraRellenoChica: { background: 'var(--verde-600)', height: '100%', borderRadius: 999 },
  misionFooter: { display: 'flex', justifyContent: 'space-between', fontSize: '0.8rem', gap: '.7rem' },
  recompensa: { color: 'var(--oro-500)', fontWeight: 800 },
  btnAccion: { marginTop: '.9rem', border: 0, background: 'var(--verde-600)', color: '#fff', borderRadius: 999, padding: '.55rem .85rem', fontWeight: 800, cursor: 'pointer' },
};
