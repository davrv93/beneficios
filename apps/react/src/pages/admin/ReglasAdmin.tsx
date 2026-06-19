import { useEffect, useState } from 'react';
import api from '../../services/api';

interface Regla {
  id: number;
  nombre: string;
  ratio_puntos_por_moneda: string;
  multiplicador: string;
  prioridad: number;
  activo: boolean;
  categoria?: { nombre: string };
  marca?: { nombre: string };
}

export default function ReglasAdmin() {
  const [reglas, setReglas] = useState<Regla[]>([]);

  function cargar() {
    api.get('/admin/reglas-acumulacion').then(({ data }) => setReglas(data));
  }
  useEffect(cargar, []);

  async function alternarActivo(r: Regla) {
    await api.patch(`/admin/reglas-acumulacion/${r.id}`, { activo: !r.activo });
    cargar();
  }

  return (
    <div>
      <h1 style={{ fontSize: '1.8rem', marginBottom: '1.4rem' }}>Motor de reglas de acumulación</h1>

      <div style={estilos.grid} className="tema-grid">
        {reglas.map((r) => (
          <div key={r.id} style={estilos.tarjeta} className="superficie-tema">
            <div style={estilos.header}>
              <strong>{r.nombre}</strong>
              <button onClick={() => alternarActivo(r)} style={{ ...estilos.badge, ...(r.activo ? estilos.badgeActivo : estilos.badgeInactivo) }}>
                {r.activo ? 'Activa' : 'Inactiva'}
              </button>
            </div>
            <p style={estilos.detalle}>Ratio: {r.ratio_puntos_por_moneda} pts/S· — Multiplicador: x{r.multiplicador}</p>
            <p style={estilos.detalle}>
              {r.categoria?.nombre ? `Categoría: ${r.categoria.nombre}` : 'Todas las categorías'}
              {r.marca?.nombre ? ` · Marca: ${r.marca.nombre}` : ''}
            </p>
            <p style={estilos.detalle}>Prioridad: {r.prioridad}</p>
          </div>
        ))}
      </div>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  grid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(280px, 1fr))', gap: '1rem' },
  tarjeta: { padding: '1.2rem' },
  header: { display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '0.6rem' },
  detalle: { fontSize: '0.82rem', color: 'var(--tierra-700)', margin: '0.2rem 0' },
  badge: { border: 'none', padding: '0.25rem 0.6rem', borderRadius: 999, fontSize: '0.72rem', fontWeight: 600, cursor: 'pointer' },
  badgeActivo: { background: 'var(--verde-100)', color: 'var(--verde-600)' },
  badgeInactivo: { background: 'var(--terracota-100)', color: 'var(--terracota-500)' },
};
