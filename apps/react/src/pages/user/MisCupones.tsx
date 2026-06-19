import { useEffect, useState } from 'react';
import { QRCodeSVG } from 'qrcode.react';
import api from '../../services/api';

interface Canje {
  id: number;
  codigo_canje: string;
  estado: string;
  puntos_utilizados: number;
  qr_payload: string | null;
  beneficio: { nombre: string; tipo: string };
  envio: { estado_actual: string } | null;
}

const ETIQUETAS_ESTADO: Record<string, string> = {
  confirmado: 'Activo', en_preparacion: 'En preparación', enviado: 'Enviado',
  entregado: 'Entregado', usado: 'Usado', expirado: 'Expirado', cancelado: 'Cancelado',
};

export default function MisCupones() {
  const [filtro, setFiltro] = useState<'activos' | 'usados' | 'expirados'>('activos');
  const [cupones, setCupones] = useState<Canje[]>([]);
  const [cuponAmpliado, setCuponAmpliado] = useState<Canje | null>(null);

  useEffect(() => {
    api.get(`/redemption/mis-cupones?estado=${filtro}`).then(({ data }) => setCupones(data.data ?? []));
  }, [filtro]);

  return (
    <div>
      <header style={{ marginBottom: '1.4rem' }}>
        <span style={estilos.eyebrow}>Mis logros</span>
        <h1 style={{ fontSize: '2rem' }}>Cupones y canjes</h1>
      </header>

      <div style={estilos.tabs}>
        {(['activos', 'usados', 'expirados'] as const).map((f) => (
          <button key={f} onClick={() => setFiltro(f)} style={{ ...estilos.tab, ...(filtro === f ? estilos.tabActivo : {}) }}>
            {f === 'activos' ? 'Activos' : f === 'usados' ? 'Usados' : 'Expirados'}
          </button>
        ))}
      </div>

      <div style={estilos.grid} className="tema-grid">
        {cupones.map((c) => (
          <div key={c.id} style={estilos.tarjeta} className="superficie-tema">
            <div style={estilos.estadoBadge}>{ETIQUETAS_ESTADO[c.estado] ?? c.estado}</div>
            <h3 style={{ margin: '0.6rem 0 0.2rem' }}>{c.beneficio.nombre}</h3>
            <p style={estilos.codigo}>{c.codigo_canje}</p>
            <p style={estilos.puntos}>{c.puntos_utilizados.toLocaleString('es-PE')} pts utilizados</p>

            {c.beneficio.tipo === 'digital' && c.qr_payload && (
              <button
                style={estilos.qrBoton}
                onClick={() => setCuponAmpliado(c)}
                aria-label={`Ver código QR de ${c.beneficio.nombre} en grande`}
              >
                <div style={estilos.qrMiniWrap}>
                  <QRCodeSVG value={c.qr_payload} size={72} level="M" />
                </div>
                <span style={estilos.qrTexto}>Ver QR · válido sin conexión</span>
              </button>
            )}

            {c.envio && (
              <p style={estilos.envioInfo}>📦 Envío: {c.envio.estado_actual}</p>
            )}
          </div>
        ))}
        {cupones.length === 0 && <p>No tienes cupones en esta categoría.</p>}
      </div>

      {cuponAmpliado && cuponAmpliado.qr_payload && (
        <div style={estilos.overlay} onClick={() => setCuponAmpliado(null)}>
          <div style={estilos.modal} className="superficie-tema" onClick={(e) => e.stopPropagation()}>
            <h3 style={{ marginBottom: '0.2rem' }}>{cuponAmpliado.beneficio.nombre}</h3>
            <p style={estilos.codigo}>{cuponAmpliado.codigo_canje}</p>
            <div style={estilos.qrGrandeWrap}>
              <QRCodeSVG value={cuponAmpliado.qr_payload} size={240} level="M" includeMargin />
            </div>
            <p style={estilos.modalAyuda}>Muestra este código al comercio para validar tu canje. Se generó localmente, por lo que funciona sin conexión.</p>
            <button style={estilos.cerrar} onClick={() => setCuponAmpliado(null)}>Cerrar</button>
          </div>
        </div>
      )}
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  eyebrow: { fontSize: '0.78rem', letterSpacing: '0.08em', textTransform: 'uppercase', color: 'var(--verde-600)', fontWeight: 700 },
  tabs: { display: 'flex', gap: '0.5rem', marginBottom: '1.6rem' },
  tab: { padding: '0.5rem 1.1rem', borderRadius: 999, border: '1px solid var(--crema-300)', background: 'var(--chip-bg)', fontSize: '0.85rem' },
  tabActivo: { background: 'var(--verde-600)', color: '#fff', borderColor: 'var(--verde-600)' },
  grid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: '1.2rem' },
  tarjeta: { padding: '1.3rem' },
  estadoBadge: { display: 'inline-block', fontSize: '0.7rem', fontWeight: 700, color: 'var(--verde-600)', background: 'var(--verde-100)', padding: '0.2rem 0.6rem', borderRadius: 999 },
  codigo: { fontFamily: 'monospace', fontSize: '0.85rem', color: 'var(--tierra-700)' },
  puntos: { fontSize: '0.8rem', color: 'var(--tierra-400)' },
  qrBoton: {
    marginTop: '0.8rem', padding: '0.7rem', background: 'var(--crema-200)', borderRadius: 'var(--radius-sm)',
    border: 'none', width: '100%', display: 'flex', alignItems: 'center', gap: '0.7rem', textAlign: 'left',
  },
  qrMiniWrap: { background: '#fff', padding: 4, borderRadius: 6, lineHeight: 0, flexShrink: 0 },
  qrTexto: { fontSize: '0.78rem', color: 'var(--tierra-700)', fontWeight: 600 },
  envioInfo: { fontSize: '0.82rem', marginTop: '0.6rem' },
  overlay: {
    position: 'fixed', inset: 0, background: 'rgba(43, 27, 18, 0.55)',
    display: 'flex', alignItems: 'center', justifyContent: 'center', padding: '1.2rem', zIndex: 50,
  },
  modal: { maxWidth: 340, width: '100%', padding: '1.8rem', textAlign: 'center' },
  qrGrandeWrap: { background: '#fff', padding: 14, borderRadius: 10, display: 'inline-flex', margin: '1.2rem 0' },
  modalAyuda: { fontSize: '0.8rem', color: 'var(--tierra-400)', marginBottom: '1.2rem' },
  cerrar: { padding: '0.6rem 1.4rem', background: 'var(--verde-600)', color: '#fff', border: 'none', borderRadius: 'var(--radius-sm)', fontWeight: 600 },
};
