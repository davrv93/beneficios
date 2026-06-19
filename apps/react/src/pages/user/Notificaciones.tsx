import { useEffect, useState } from 'react';
import api from '../../services/api';
import { conectarSocket } from '../../services/socket';

interface Notificacion {
  id: number;
  tipo: string;
  titulo: string;
  cuerpo: string;
  leida: boolean;
  created_at: string;
}

export default function Notificaciones() {
  const [notificaciones, setNotificaciones] = useState<Notificacion[]>([]);

  function cargar() {
    api.get('/notifications?per_page=20').then(({ data }) => setNotificaciones(data.data ?? []));
  }

  useEffect(() => {
    cargar();
    const socket = conectarSocket();
    socket.on('notificacion:nueva', cargar);
    return () => { socket.off('notificacion:nueva', cargar); };
  }, []);

  async function marcarLeida(id: number) {
    await api.patch(`/notifications/${id}/leida`);
    setNotificaciones((prev) => prev.map((n) => (n.id === id ? { ...n, leida: true } : n)));
  }

  return (
    <div>
      <header style={{ marginBottom: '1.6rem' }}>
        <span style={estilos.eyebrow}>Centro de notificaciones</span>
        <h1 style={{ fontSize: '2rem' }}>Novedades</h1>
      </header>

      <div style={estilos.lista}>
        {notificaciones.map((n) => (
          <div
            key={n.id}
            style={{ ...estilos.item, ...(n.leida ? {} : estilos.itemNoLeida) }}
            className="superficie-tema"
            onClick={() => !n.leida && marcarLeida(n.id)}
          >
            <div style={estilos.itemHeader}>
              <strong>{n.titulo}</strong>
              <span style={estilos.fecha}>{new Date(n.created_at).toLocaleString('es-PE')}</span>
            </div>
            <p style={estilos.cuerpo}>{n.cuerpo}</p>
          </div>
        ))}
        {notificaciones.length === 0 && <p>No tienes notificaciones todavía.</p>}
      </div>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  eyebrow: { fontSize: '0.78rem', letterSpacing: '0.08em', textTransform: 'uppercase', color: 'var(--verde-600)', fontWeight: 700 },
  lista: { display: 'flex', flexDirection: 'column', gap: '0.7rem', maxWidth: 640 },
  item: { padding: '1rem 1.3rem', cursor: 'pointer' },
  itemNoLeida: { borderLeft: '4px solid var(--oro-500)' },
  itemHeader: { display: 'flex', justifyContent: 'space-between', alignItems: 'baseline' },
  fecha: { fontSize: '0.72rem', color: 'var(--tierra-400)' },
  cuerpo: { fontSize: '0.85rem', color: 'var(--tierra-700)', margin: '0.3rem 0 0' },
};
