import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useWallet } from '../../hooks/useWallet';
import api from '../../services/api';

interface Transaccion {
  id: number;
  tipo: string;
  puntos: number;
  descripcion: string;
  origen?: string;
  ciclo_academico?: string;
  fecha_expiracion?: string;
  created_at: string;
}

interface Recompensa {
  id: number;
  nombre: string;
  subtitulo?: string;
  puntos_requeridos: number;
  puede_canjear?: boolean;
  tipo_recompensa_universidad?: string;
}

export default function Wallet() {
  const navigate = useNavigate();
  const { wallet, cargando } = useWallet();
  const [transacciones, setTransacciones] = useState<Transaccion[]>([]);
  const [recompensas, setRecompensas] = useState<Recompensa[]>([]);

  useEffect(() => {
    api.get('/wallet/transacciones?per_page=10').then(({ data }) => setTransacciones(data.data ?? []));
    api.get('/wallet/recompensas').then(({ data }) => setRecompensas(data.items ?? []));
  }, [wallet?.saldo_actual]);

  if (cargando) return <p>Cargando tu billetera...</p>;

  return (
    <div>
      <header style={{ marginBottom: '1.5rem' }}>
        <span style={estilos.eyebrow}>Billetera de puntos</span>
        <h1 style={{ fontSize: '2rem', marginBottom: '.35rem' }}>Saldo y recompensas UPeU</h1>
        <p style={estilos.subtitulo}>Consulta saldo, movimientos ganados/gastados y recompensas universitarias disponibles.</p>
      </header>

      <section style={estilos.tarjetaSaldo}>
        <div>
          <div style={estilos.saldoLabel}>Puntos disponibles</div>
          <div style={estilos.saldoNumero}>{wallet?.saldo_actual?.toLocaleString('es-PE') ?? 0}</div>
          <div style={estilos.expiracion}>{wallet?.arquitectura_puntos?.mensaje ?? 'Los puntos se gestionan por ciclo académico.'}</div>
        </div>
        <div style={estilos.statsFila}>
          <div><div style={estilos.statLabel}>Acumulados</div><div style={estilos.statNumero}>{wallet?.puntos_acumulados_total?.toLocaleString('es-PE') ?? 0}</div></div>
          <div><div style={estilos.statLabel}>Canjeados</div><div style={estilos.statNumero}>{wallet?.puntos_canjeados_total?.toLocaleString('es-PE') ?? 0}</div></div>
          <div><div style={estilos.statLabel}>Expirados</div><div style={estilos.statNumero}>{wallet?.puntos_expirados_total?.toLocaleString('es-PE') ?? 0}</div></div>
        </div>
      </section>

      {wallet?.proximos_a_vencer && wallet.proximos_a_vencer.length > 0 && (
        <section style={estilos.alertaVencimiento}>
          <strong>Puntos por vencer:</strong>{' '}
          {wallet.proximos_a_vencer.map((lote: any, i: number) => (
            <span key={i}>{lote.puntos} pts en {lote.dias_restantes} día(s){i < wallet.proximos_a_vencer.length - 1 ? ' · ' : ''}</span>
          ))}
        </section>
      )}

      <section style={{ marginTop: '2rem' }}>
        <div style={estilos.sectionHead}>
          <div>
            <span style={estilos.eyebrow}>Catálogo interno</span>
            <h3 style={{ margin: 0 }}>Recompensas de la universidad</h3>
          </div>
          <button style={estilos.linkBtn} onClick={() => navigate('/catalogo')}>Ver catálogo</button>
        </div>
        <div style={estilos.rewardsGrid}>
          {recompensas.slice(0, 6).map((r) => (
            <button key={r.id} style={{ ...estilos.rewardCard, opacity: r.puede_canjear === false ? .72 : 1 }} onClick={() => navigate(`/canjear/${r.id}`)}>
              <strong>{r.nombre}</strong>
              <span>{r.subtitulo}</span>
              <em>{r.puntos_requeridos?.toLocaleString('es-PE')} pts</em>
              {r.puede_canjear === false && <small>Saldo insuficiente</small>}
            </button>
          ))}
          {recompensas.length === 0 && <p style={{ color: 'var(--tierra-400)' }}>Aún no hay recompensas universitarias configuradas.</p>}
        </div>
      </section>

      <section style={{ marginTop: '2.2rem' }}>
        <h3 style={{ marginBottom: '1rem' }}>Historial reciente</h3>
        <div style={estilos.listaTransacciones}>
          {transacciones.length === 0 && <p style={{ color: 'var(--tierra-400)' }}>Aún no tienes movimientos.</p>}
          {transacciones.map((t) => (
            <div key={t.id} style={estilos.filaTransaccion} className="superficie-tema">
              <div>
                <div style={estilos.txDescripcion}>{t.descripcion || t.tipo}</div>
                <div style={estilos.txFecha}>{new Date(t.created_at).toLocaleString('es-PE')} {t.ciclo_academico ? `· ciclo ${t.ciclo_academico}` : ''}</div>
              </div>
              <div style={{ ...estilos.txPuntos, color: t.puntos >= 0 ? 'var(--verde-600)' : 'var(--terracota-500)' }}>
                {t.puntos >= 0 ? '+' : ''}{t.puntos}
              </div>
            </div>
          ))}
        </div>
      </section>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  eyebrow: { fontSize: '0.72rem', letterSpacing: '0.08em', textTransform: 'uppercase', color: 'var(--verde-600)', fontWeight: 800 },
  subtitulo: { color: 'var(--tierra-700)', margin: 0, maxWidth: 800 },
  tarjetaSaldo: { background: 'var(--accent-bg)', color: '#fff', borderRadius: 'var(--surface-radius)', padding: '2rem 2.2rem', display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '1.5rem', boxShadow: 'var(--surface-shadow)' },
  saldoLabel: { fontSize: '0.85rem', opacity: 0.85 },
  saldoNumero: { fontFamily: 'var(--font-display)', fontSize: '3.2rem', fontWeight: 800 },
  expiracion: { marginTop: '.4rem', fontSize: '.78rem', opacity: .85, maxWidth: 430 },
  statsFila: { display: 'flex', gap: '1.4rem', flexWrap: 'wrap' },
  statLabel: { fontSize: '0.75rem', opacity: 0.8 },
  statNumero: { fontSize: '1.25rem', fontWeight: 800 },
  alertaVencimiento: { marginTop: '1.2rem', background: 'var(--terracota-100)', color: 'var(--terracota-500)', padding: '0.9rem 1.2rem', borderRadius: 'var(--radius-sm)', fontSize: '0.88rem' },
  sectionHead: { display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: '1rem', marginBottom: '.8rem' },
  linkBtn: { border: '1px solid var(--verde-600)', background: '#fff', color: 'var(--verde-600)', borderRadius: 999, padding: '.45rem .85rem', fontWeight: 800, cursor: 'pointer' },
  rewardsGrid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))', gap: '.8rem' },
  rewardCard: { textAlign: 'left', border: '1px solid var(--crema-300)', background: '#fff', borderRadius: 'var(--radius-sm)', padding: '1rem', display: 'grid', gap: '.3rem', cursor: 'pointer' },
  listaTransacciones: { display: 'flex', flexDirection: 'column', gap: '0.6rem' },
  filaTransaccion: { display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '0.9rem 1.2rem' },
  txDescripcion: { fontWeight: 700, fontSize: '0.9rem' },
  txFecha: { fontSize: '0.75rem', color: 'var(--tierra-400)' },
  txPuntos: { fontWeight: 800, fontSize: '1.05rem' },
};
