import { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import api from '../../services/api';

interface Beneficio {
  id: number;
  nombre: string;
  subtitulo?: string;
  descripcion: string;
  puntos_requeridos: number;
  modo_canje: string;
  precio_efectivo_complemento: string;
  tipo: string;
  distancia_km?: number;
  es_recompensa_universidad?: boolean;
  marca?: { nombre: string };
  categoria?: { nombre: string; slug: string; grupo_catalogo?: string };
  tienda_cercana?: { nombre: string; direccion?: string; distancia_km?: number };
}

interface Categoria { id: number; nombre: string; slug: string; grupo_catalogo?: string; }

const grupos = [
  { slug: '', label: 'Todo' },
  { slug: 'alimentacion', label: 'Alimentación' },
  { slug: 'salud', label: 'Salud' },
  { slug: 'educacion', label: 'Educación' },
  { slug: 'tecnologia', label: 'Tecnología' },
];

export default function Catalogo() {
  const navigate = useNavigate();
  const [beneficios, setBeneficios] = useState<Beneficio[]>([]);
  const [cercanos, setCercanos] = useState<Beneficio[]>([]);
  const [categorias, setCategorias] = useState<Categoria[]>([]);
  const [categoriaActiva, setCategoriaActiva] = useState<string>('');
  const [grupoActivo, setGrupoActivo] = useState<string>('');
  const [busqueda, setBusqueda] = useState('');
  const [usarCercania, setUsarCercania] = useState(false);
  const [geo, setGeo] = useState<{ lat: number; lng: number } | null>(null);
  const [geoMsg, setGeoMsg] = useState('');
  const [cargando, setCargando] = useState(true);

  useEffect(() => {
    api.get('/catalog/categorias').then(({ data }) => setCategorias(data));
  }, []);

  useEffect(() => {
    if (!usarCercania || geo) return;
    if (!navigator.geolocation) {
      setGeoMsg('Tu navegador no expone geolocalización. Mostramos catálogo general.');
      setUsarCercania(false);
      return;
    }
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        setGeo({ lat: pos.coords.latitude, lng: pos.coords.longitude });
        setGeoMsg('Mostrando beneficios físicamente cercanos a tu ubicación.');
      },
      () => {
        setGeoMsg('No se autorizó ubicación. Puedes seguir usando el catálogo general.');
        setUsarCercania(false);
      },
      { enableHighAccuracy: true, timeout: 9000 },
    );
  }, [usarCercania, geo]);

  useEffect(() => {
    setCargando(true);
    const params = new URLSearchParams();
    if (categoriaActiva) params.set('categoria', categoriaActiva);
    if (grupoActivo) params.set('grupo', grupoActivo);
    if (busqueda) params.set('q', busqueda);
    if (usarCercania && geo) {
      params.set('lat', String(geo.lat));
      params.set('lng', String(geo.lng));
      params.set('radio_km', '5');
    }

    const debounce = setTimeout(() => {
      Promise.all([
        api.get(`/catalog/beneficios?${params}`),
        geo ? api.get(`/catalog/inteligente?lat=${geo.lat}&lng=${geo.lng}&radio_km=5`) : Promise.resolve({ data: { cercanos: [] } }),
      ]).then(([beneficiosResp, inteligenteResp]) => {
        setBeneficios(beneficiosResp.data.data ?? []);
        setCercanos(inteligenteResp.data.cercanos ?? []);
      }).finally(() => setCargando(false));
    }, 300);

    return () => clearTimeout(debounce);
  }, [categoriaActiva, grupoActivo, busqueda, usarCercania, geo]);

  const beneficiosOrdenados = useMemo(() => {
    return [...beneficios].sort((a, b) => Number(b.es_recompensa_universidad) - Number(a.es_recompensa_universidad));
  }, [beneficios]);

  return (
    <div>
      <header style={{ marginBottom: '1.2rem' }}>
        <span style={estilos.eyebrow}>Catálogo inteligente</span>
        <h1 style={{ fontSize: '2rem', marginBottom: '.35rem' }}>Beneficios disponibles</h1>
        <p style={estilos.subtitulo}>Filtra por Alimentación, Salud, Educación o Tecnología y prioriza descuentos cerca del campus o de tu ubicación.</p>
      </header>

      <section style={estilos.panelFiltros} className="superficie-tema">
        <input
          placeholder="Buscar beneficio, marca o recompensa..."
          value={busqueda}
          onChange={(e) => setBusqueda(e.target.value)}
          style={estilos.buscador}
        />
        <button type="button" style={{ ...estilos.btnGeo, ...(usarCercania ? estilos.btnGeoActivo : {}) }} onClick={() => setUsarCercania((v) => !v)}>
          {usarCercania ? 'Cercanos activos' : 'Usar ubicación'}
        </button>
      </section>
      {geoMsg && <p style={estilos.geoMsg}>{geoMsg}</p>}

      <div style={estilos.filtros}>
        {grupos.map((g) => (
          <button key={g.slug || 'todo'} onClick={() => { setGrupoActivo(g.slug); setCategoriaActiva(''); }} style={{ ...estilos.chip, ...(grupoActivo === g.slug ? estilos.chipActivo : {}) }}>
            {g.label}
          </button>
        ))}
      </div>

      <div style={estilos.filtrosSecundarios}>
        <button onClick={() => setCategoriaActiva('')} style={{ ...estilos.chipSoft, ...(categoriaActiva === '' ? estilos.chipActivoSoft : {}) }}>Todas las categorías</button>
        {categorias.map((c) => (
          <button key={c.id} onClick={() => { setCategoriaActiva(c.slug); setGrupoActivo(''); }} style={{ ...estilos.chipSoft, ...(categoriaActiva === c.slug ? estilos.chipActivoSoft : {}) }}>
            {c.nombre}
          </button>
        ))}
      </div>

      {cercanos.length > 0 && (
        <section style={estilos.cercanosBox}>
          <div style={estilos.sectionHead}>
            <div>
              <span style={estilos.eyebrow}>Cerca de ti</span>
              <h3 style={{ margin: 0 }}>Descuentos próximos</h3>
            </div>
          </div>
          <div style={estilos.cercanosFila}>
            {cercanos.slice(0, 4).map((b) => (
              <button key={`near-${b.id}`} style={estilos.cercanoCard} onClick={() => navigate(`/canjear/${b.id}`)}>
                <strong>{b.nombre}</strong>
                <span>{b.marca?.nombre}</span>
                {b.distancia_km != null && <em>{b.distancia_km} km</em>}
              </button>
            ))}
          </div>
        </section>
      )}

      {cargando ? (
        <div style={estilos.skeletonGrid}>{Array.from({ length: 6 }).map((_, i) => <div key={i} style={estilos.skeleton} />)}</div>
      ) : (
        <div style={estilos.grid} className="tema-grid">
          {beneficiosOrdenados.map((b) => (
            <article key={b.id} style={estilos.tarjeta} className="superficie-tema" onClick={() => navigate(`/canjear/${b.id}`)}>
              <div style={estilos.tarjetaTop}>
                <span style={estilos.tarjetaCategoria}>{b.categoria?.nombre}</span>
                {b.es_recompensa_universidad && <span style={estilos.badgeU}>UPeU</span>}
              </div>
              <h3 style={estilos.tarjetaNombre}>{b.nombre}</h3>
              {b.subtitulo && <p style={estilos.subBeneficio}>{b.subtitulo}</p>}
              <p style={estilos.tarjetaMarca}>{b.marca?.nombre}</p>
              <p style={estilos.tarjetaDescripcion}>{b.descripcion}</p>
              <div style={estilos.tarjetaFooter}>
                <span style={estilos.puntos}>{b.puntos_requeridos.toLocaleString('es-PE')} pts</span>
                {b.modo_canje === 'mixto' && <span style={estilos.mixto}>+ S/ {b.precio_efectivo_complemento}</span>}
              </div>
            </article>
          ))}
          {beneficios.length === 0 && <p>No se encontraron beneficios con esos filtros.</p>}
        </div>
      )}
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  eyebrow: { fontSize: '0.72rem', letterSpacing: '0.08em', textTransform: 'uppercase', color: 'var(--verde-600)', fontWeight: 800 },
  subtitulo: { color: 'var(--tierra-700)', margin: 0, maxWidth: 820, lineHeight: 1.45 },
  panelFiltros: { display: 'flex', gap: '.7rem', alignItems: 'center', padding: '1rem', marginBottom: '.8rem', flexWrap: 'wrap' },
  buscador: { flex: 1, minWidth: 260, padding: '0.75rem 1rem', borderRadius: 'var(--radius-sm)', border: '1px solid var(--crema-300)', fontSize: '0.95rem' },
  btnGeo: { border: '1px solid var(--verde-600)', color: 'var(--verde-600)', background: '#fff', borderRadius: 999, padding: '.72rem 1rem', fontWeight: 800, cursor: 'pointer' },
  btnGeoActivo: { background: 'var(--verde-600)', color: '#fff' },
  geoMsg: { fontSize: '.82rem', color: 'var(--tierra-700)', margin: '.2rem 0 1rem' },
  filtros: { display: 'flex', gap: '0.5rem', flexWrap: 'wrap', marginBottom: '.8rem' },
  filtrosSecundarios: { display: 'flex', gap: '0.4rem', flexWrap: 'wrap', marginBottom: '1.4rem' },
  chip: { padding: '0.48rem 1rem', borderRadius: 999, border: '1px solid var(--crema-300)', background: 'var(--chip-bg)', fontSize: '0.82rem', color: 'var(--tierra-700)', fontWeight: 700 },
  chipActivo: { background: 'var(--verde-600)', color: '#fff', borderColor: 'var(--verde-600)' },
  chipSoft: { padding: '0.35rem .8rem', borderRadius: 999, border: '1px solid var(--crema-300)', background: '#fff', fontSize: '0.76rem', color: 'var(--tierra-700)' },
  chipActivoSoft: { background: 'var(--crema-200)', color: 'var(--tierra-900)' },
  cercanosBox: { margin: '1rem 0 1.6rem' },
  sectionHead: { display: 'flex', justifyContent: 'space-between', marginBottom: '.7rem' },
  cercanosFila: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(190px, 1fr))', gap: '.8rem' },
  cercanoCard: { textAlign: 'left', border: '1px solid var(--crema-300)', background: '#fff', borderRadius: 'var(--radius-sm)', padding: '.9rem', cursor: 'pointer', display: 'grid', gap: '.25rem' },
  grid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: '1.2rem' },
  tarjeta: { padding: '1.4rem', cursor: 'pointer', display: 'flex', flexDirection: 'column', gap: '0.4rem' },
  tarjetaTop: { display: 'flex', justifyContent: 'space-between', gap: '.6rem', alignItems: 'center' },
  tarjetaCategoria: { fontSize: '0.7rem', textTransform: 'uppercase', letterSpacing: '0.06em', color: 'var(--verde-600)', fontWeight: 800 },
  badgeU: { background: 'var(--oro-500)', color: '#fff', borderRadius: 999, padding: '.15rem .45rem', fontSize: '.68rem', fontWeight: 800 },
  tarjetaNombre: { fontSize: '1.05rem', margin: '0.2rem 0' },
  subBeneficio: { fontSize: '.8rem', color: 'var(--verde-600)', margin: 0, fontWeight: 700 },
  tarjetaMarca: { fontSize: '0.8rem', color: 'var(--tierra-400)', margin: 0 },
  tarjetaDescripcion: { fontSize: '0.82rem', color: 'var(--tierra-700)', flex: 1, margin: '0.4rem 0' },
  tarjetaFooter: { display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: '0.6rem' },
  puntos: { fontWeight: 800, color: 'var(--tierra-900)' },
  mixto: { fontSize: '0.78rem', color: 'var(--oro-500)', fontWeight: 700 },
  skeletonGrid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: '1rem' },
  skeleton: { height: 180, background: 'linear-gradient(90deg,#f1f5f9 25%,#e2e8f0 50%,#f1f5f9 75%)', backgroundSize: '200% 100%', borderRadius: 'var(--radius-sm)' },
};
