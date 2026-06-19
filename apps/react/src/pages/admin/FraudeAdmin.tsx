import { useEffect, useState } from 'react';
import api from '../../services/api';

interface Alerta {
  id: number;
  tipo: string;
  severidad: string;
  estado: string;
  descripcion: string;
  usuario: { nombres: string; apellidos: string; codigo_upeu: string };
}

const COLOR_SEVERIDAD: Record<string, string> = {
  baja: 'var(--plata-500)', media: 'var(--oro-500)', alta: 'var(--terracota-500)', critica: '#8B1E1E',
};

export default function FraudeAdmin() {
  const [alertas, setAlertas] = useState<Alerta[]>([]);
  const [filtroEstado, setFiltroEstado] = useState('abierta');

  function cargar() {
    api.get(`/admin/fraude?estado=${filtroEstado}`).then(({ data }) => setAlertas(data.data ?? []));
  }
  useEffect(cargar, [filtroEstado]);

  async function revisar(id: number, decision: string) {
    await api.patch(`/admin/fraude/${id}/revisar`, { decision });
    cargar();
  }

  return (
    <div>
      <header style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '1.4rem' }}>
        <h1 style={{ fontSize: '1.8rem' }}>Prevención de fraude</h1>
        <select value={filtroEstado} onChange={(e) => setFiltroEstado(e.target.value)} style={estilos.select}>
          <option value="abierta">Abiertas</option>
          <option value="confirmada">Confirmadas</option>
          <option value="revisada_falso_positivo">Falsos positivos</option>
          <option value="cuenta_bloqueada">Cuentas bloqueadas</option>
        </select>
      </header>

      <div style={estilos.lista}>
        {alertas.map((a) => (
          <div key={a.id} style={estilos.tarjeta} className="superficie-tema">
            <div style={{ ...estilos.severidad, background: COLOR_SEVERIDAD[a.severidad] }}>{a.severidad}</div>
            <div style={{ flex: 1 }}>
              <strong>{a.usuario?.nombres} {a.usuario?.apellidos}</strong>
              <span style={estilos.codigo}> · {a.usuario?.codigo_upeu}</span>
              <p style={estilos.descripcion}>{a.descripcion}</p>
            </div>
            {a.estado === 'abierta' && (
              <div style={estilos.acciones}>
                <button onClick={() => revisar(a.id, 'falso_positivo')} style={estilos.botonSecundario}>Falso positivo</button>
                <button onClick={() => revisar(a.id, 'confirmar')} style={estilos.botonAlerta}>Confirmar</button>
                <button onClick={() => revisar(a.id, 'bloquear_cuenta')} style={estilos.botonPeligro}>Bloquear cuenta</button>
              </div>
            )}
          </div>
        ))}
        {alertas.length === 0 && <p>No hay alertas en este estado.</p>}
      </div>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  select: { padding: '0.5rem 0.8rem', borderRadius: 'var(--radius-sm)', border: '1px solid var(--crema-300)' },
  lista: { display: 'flex', flexDirection: 'column', gap: '0.8rem' },
  tarjeta: { padding: '1rem 1.3rem', display: 'flex', gap: '1rem', alignItems: 'center' },
  severidad: { color: '#fff', padding: '0.3rem 0.7rem', borderRadius: 999, fontSize: '0.72rem', fontWeight: 700, textTransform: 'uppercase' },
  codigo: { color: 'var(--tierra-400)', fontSize: '0.82rem' },
  descripcion: { fontSize: '0.85rem', color: 'var(--tierra-700)', margin: '0.3rem 0 0' },
  acciones: { display: 'flex', gap: '0.4rem' },
  botonSecundario: { padding: '0.4rem 0.7rem', borderRadius: 'var(--radius-sm)', border: '1px solid var(--crema-300)', background: 'var(--chip-bg)', fontSize: '0.75rem' },
  botonAlerta: { padding: '0.4rem 0.7rem', borderRadius: 'var(--radius-sm)', border: 'none', background: 'var(--oro-500)', color: '#fff', fontSize: '0.75rem' },
  botonPeligro: { padding: '0.4rem 0.7rem', borderRadius: 'var(--radius-sm)', border: 'none', background: '#8B1E1E', color: '#fff', fontSize: '0.75rem' },
};
