import { useEffect, useState } from 'react';
import { BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer } from 'recharts';
import api from '../../services/api';
import { conectarSocket } from '../../services/socket';

interface Resumen {
  usuarios_activos: number;
  tasa_redencion: { usuarios_elegibles: number; usuarios_que_canjearon: number; porcentaje: number };
  breakage: { puntos_emitidos: number; puntos_expirados: number; breakage_rate_porcentaje: number };
  puntos_emitidos_periodo: number;
  puntos_canjeados_periodo: number;
  canjes_periodo: number;
  alertas_fraude_abiertas: number;
}

interface BeneficioPopular {
  beneficio_id: number;
  total_canjes: number;
  puntos_totales: number;
  beneficio: { nombre: string };
}

export default function DashboardAdmin() {
  const [resumen, setResumen] = useState<Resumen | null>(null);
  const [populares, setPopulares] = useState<BeneficioPopular[]>([]);
  const [alertaToast, setAlertaToast] = useState<string | null>(null);

  function cargar() {
    api.get('/admin/dashboard/resumen').then(({ data }) => setResumen(data));
    api.get('/admin/dashboard/beneficios-populares?limite=6').then(({ data }) => setPopulares(data));
  }

  useEffect(() => {
    cargar();
    const socket = conectarSocket();
    const onAlerta = (payload: any) => {
      setAlertaToast(`⚠ ${payload.descripcion}`);
      cargar();
      setTimeout(() => setAlertaToast(null), 8000);
    };
    socket.on('admin:alerta_fraude', onAlerta);
    return () => { socket.off('admin:alerta_fraude', onAlerta); };
  }, []);

  if (!resumen) return <p>Cargando métricas...</p>;

  const datosGrafico = populares.map((p) => ({ nombre: p.beneficio?.nombre?.slice(0, 18) ?? '—', canjes: p.total_canjes }));

  return (
    <div>
      {alertaToast && <div style={estilos.toast}>{alertaToast}</div>}

      <h1 style={{ fontSize: '1.8rem', marginBottom: '1.6rem' }}>Resumen del programa</h1>

      <div style={estilos.kpiGrid} className="tema-grid">
        <Kpi titulo="Usuarios activos (30d)" valor={resumen.usuarios_activos} />
        <Kpi titulo="Tasa de redención" valor={`${resumen.tasa_redencion.porcentaje}%`} />
        <Kpi titulo="Breakage rate" valor={`${resumen.breakage.breakage_rate_porcentaje}%`} />
        <Kpi titulo="Canjes (30d)" valor={resumen.canjes_periodo} />
        <Kpi titulo="Puntos emitidos (30d)" valor={resumen.puntos_emitidos_periodo.toLocaleString('es-PE')} />
        <Kpi titulo="Alertas de fraude abiertas" valor={resumen.alertas_fraude_abiertas} alerta={resumen.alertas_fraude_abiertas > 0} />
      </div>

      <h3 style={{ margin: '2rem 0 1rem' }}>Beneficios más populares</h3>
      <div style={estilos.chartBox} className="superficie-tema">
        <ResponsiveContainer width="100%" height={280}>
          <BarChart data={datosGrafico}>
            <XAxis dataKey="nombre" tick={{ fontSize: 11 }} />
            <YAxis tick={{ fontSize: 11 }} />
            <Tooltip />
            <Bar dataKey="canjes" fill="#3F6B3E" radius={[6, 6, 0, 0]} />
          </BarChart>
        </ResponsiveContainer>
      </div>
    </div>
  );
}

function Kpi({ titulo, valor, alerta }: { titulo: string; valor: string | number; alerta?: boolean }) {
  return (
    <div style={{ ...estilos.kpi, ...(alerta ? estilos.kpiAlerta : {}) }} className="superficie-tema">
      <div style={estilos.kpiTitulo}>{titulo}</div>
      <div style={estilos.kpiValor}>{valor}</div>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  kpiGrid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(200px, 1fr))', gap: '1rem' },
  kpi: { padding: '1.2rem' },
  kpiAlerta: { background: 'var(--terracota-100)' },
  kpiTitulo: { fontSize: '0.78rem', color: 'var(--tierra-700)' },
  kpiValor: { fontSize: '1.8rem', fontWeight: 700, fontFamily: 'var(--font-display)' },
  chartBox: { padding: '1.4rem' },
  toast: {
    position: 'fixed', top: 20, right: 20, background: 'var(--terracota-500)', color: '#fff',
    padding: '0.9rem 1.4rem', borderRadius: 'var(--radius-sm)', zIndex: 100, maxWidth: 360, fontSize: '0.85rem',
  },
};
