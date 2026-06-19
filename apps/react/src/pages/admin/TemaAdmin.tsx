import { TEMAS, useTema } from '../../context/ThemeContext';

const PREVIEWS: Record<string, React.CSSProperties> = {
  clasico: { background: '#FFFFFF', border: 'none', boxShadow: '0 2px 14px rgba(43,27,18,0.08)' },
  glass: {
    background: 'rgba(255,255,255,0.46)',
    border: '1px solid rgba(255,255,255,0.55)',
    boxShadow: '0 8px 32px rgba(43,27,18,0.18)',
    backdropFilter: 'blur(10px)',
  },
  bento: { background: '#FFFFFF', border: '1px solid var(--crema-300)', borderTop: '5px solid var(--verde-600)', boxShadow: '0 1px 2px rgba(43,27,18,0.06)' },
  brutal: { background: '#FFFFFF', border: '3px solid var(--tierra-900)', boxShadow: '6px 6px 0 var(--tierra-900)', borderRadius: 4 },
};

const FONDOS_PREVIEW: Record<string, React.CSSProperties> = {
  clasico: { background: 'var(--crema-100)' },
  glass: {
    background:
      'radial-gradient(circle at 10% 12%, rgba(199,154,61,0.35), transparent 42%), radial-gradient(circle at 85% 18%, rgba(63,107,62,0.4), transparent 45%), linear-gradient(160deg, #DCEBD9, #F2E9D8 60%, #DCEBD9)',
  },
  bento: { background: '#F2E9D8' },
  brutal: { background: 'var(--crema-100)' },
};

export default function TemaAdmin() {
  const { tema, setTema } = useTema();

  return (
    <div>
      <header style={{ marginBottom: '0.4rem' }}>
        <h1 style={{ fontSize: '1.8rem' }}>Apariencia de la app</h1>
      </header>
      <p style={{ color: 'var(--tierra-700)', maxWidth: 640, marginBottom: '1.8rem' }}>
        Elige el tema visual del programa de fidelidad. El cambio se aplica de inmediato
        en este navegador (web), tanto en la vista de usuario como en este panel. Cada
        persona que ingrese conserva su propia preferencia.
      </p>

      <div style={estilos.grid}>
        {TEMAS.map((t) => (
          <button
            key={t.id}
            onClick={() => setTema(t.id)}
            style={{
              ...estilos.opcion,
              ...(tema === t.id ? estilos.opcionActiva : {}),
            }}
          >
            <div style={{ ...estilos.previewFondo, ...FONDOS_PREVIEW[t.id] }}>
              <div style={{ ...estilos.previewTarjeta, ...PREVIEWS[t.id] }}>
                <div style={estilos.previewLinea} />
                <div style={{ ...estilos.previewLinea, width: '60%' }} />
              </div>
              <div style={{ ...estilos.previewTarjeta, ...PREVIEWS[t.id], width: '38%' }} />
            </div>
            <div style={estilos.opcionInfo}>
              <div style={estilos.opcionHeader}>
                <strong>{t.nombre}</strong>
                {tema === t.id && <span style={estilos.chipActivo}>Activo</span>}
              </div>
              <p style={estilos.opcionDescripcion}>{t.descripcion}</p>
            </div>
          </button>
        ))}
      </div>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  grid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(280px, 1fr))', gap: '1.4rem' },
  opcion: {
    textAlign: 'left', padding: 0, border: '2px solid var(--crema-300)', borderRadius: 'var(--radius-md)',
    background: '#fff', overflow: 'hidden', cursor: 'pointer', transition: 'border-color 0.15s ease, transform 0.1s ease',
  },
  opcionActiva: { borderColor: 'var(--verde-600)' },
  previewFondo: {
    padding: '1.1rem', display: 'flex', gap: '0.6rem', alignItems: 'flex-start', height: 110,
  },
  previewTarjeta: { flex: 1, borderRadius: 10, padding: '0.7rem', display: 'flex', flexDirection: 'column', gap: '0.4rem' },
  previewLinea: { height: 6, width: '85%', borderRadius: 999, background: 'rgba(43,27,18,0.18)' },
  opcionInfo: { padding: '0.9rem 1.1rem 1.1rem' },
  opcionHeader: { display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '0.3rem' },
  chipActivo: { fontSize: '0.68rem', fontWeight: 700, color: 'var(--verde-600)', background: 'var(--verde-100)', padding: '0.15rem 0.5rem', borderRadius: 999 },
  opcionDescripcion: { fontSize: '0.8rem', color: 'var(--tierra-700)', margin: 0, lineHeight: 1.4 },
};
