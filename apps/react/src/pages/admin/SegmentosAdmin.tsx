import { useEffect, useState } from 'react';
import api from '../../services/api';

interface Segmento {
  id: number;
  nombre: string;
  descripcion: string;
  es_dinamico: boolean;
  usuarios_count: number;
}

export default function SegmentosAdmin() {
  const [segmentos, setSegmentos] = useState<Segmento[]>([]);

  useEffect(() => {
    api.get('/admin/segmentos').then(({ data }) => setSegmentos(data));
  }, []);

  return (
    <div>
      <h1 style={{ fontSize: '1.8rem', marginBottom: '1.4rem' }}>Segmentos de usuarios</h1>

      <div style={estilos.grid} className="tema-grid">
        {segmentos.map((s) => (
          <div key={s.id} style={estilos.tarjeta} className="superficie-tema">
            <div style={estilos.header}>
              <strong>{s.nombre}</strong>
              {s.es_dinamico && <span style={estilos.badge}>Dinámico</span>}
            </div>
            <p style={estilos.descripcion}>{s.descripcion}</p>
            <div style={estilos.contador}>{s.usuarios_count} usuario(s)</div>
          </div>
        ))}
      </div>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  grid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: '1rem' },
  tarjeta: { padding: '1.2rem' },
  header: { display: 'flex', justifyContent: 'space-between', alignItems: 'center' },
  badge: { fontSize: '0.7rem', background: 'var(--verde-100)', color: 'var(--verde-600)', padding: '0.2rem 0.5rem', borderRadius: 999 },
  descripcion: { fontSize: '0.82rem', color: 'var(--tierra-700)', minHeight: 40 },
  contador: { fontWeight: 700, fontSize: '1.3rem', fontFamily: 'var(--font-display)' },
};
