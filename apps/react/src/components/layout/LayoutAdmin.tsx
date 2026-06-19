import { NavLink, Outlet } from 'react-router-dom';
import { useAuth } from '../../context/AuthContext';

const items = [
  { to: '/admin', label: 'Dashboard' },
  { to: '/admin/catalogo', label: 'Catálogo' },
  { to: '/admin/importacion-identidad', label: 'Importación CSV' },
  { to: '/admin/reglas', label: 'Reglas de acumulación' },
  { to: '/admin/actividades', label: 'Actividades de puntos' },
  { to: '/admin/fraude', label: 'Prevención de fraude' },
  { to: '/admin/segmentos', label: 'Segmentos' },
  { to: '/admin/apariencia', label: 'Apariencia' },
];

export default function LayoutAdmin() {
  const { logout } = useAuth();
  return (
    <div style={estilos.contenedor}>
      <header style={estilos.header}>
        <div><strong style={estilos.marca}>UPeU Fidelidad</strong><span style={estilos.marcaSub}> · Panel administrador</span></div>
        <nav style={estilos.nav}>
          {items.map((item) => (
            <NavLink key={item.to} to={item.to} end={item.to === '/admin'} style={({ isActive }) => ({ ...estilos.navItem, ...(isActive ? estilos.navItemActivo : {}) })}>{item.label}</NavLink>
          ))}
        </nav>
        <div style={{ display: 'flex', gap: '0.8rem' }}><NavLink to="/" style={estilos.volver}>← Vista usuario</NavLink><button onClick={logout} style={estilos.botonSalir}>Salir</button></div>
      </header>
      <main style={estilos.contenido}><Outlet /></main>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  contenedor: { minHeight: '100vh', background: 'var(--page-bg)' },
  header: { display: 'flex', alignItems: 'center', gap: '1.6rem', padding: '1rem 2rem', background: 'var(--header-bg)', color: '#fff', position: 'sticky', top: 0, zIndex: 10, flexWrap: 'wrap' },
  marca: { fontFamily: 'var(--font-display)' }, marcaSub: { fontSize: '0.8rem', opacity: 0.7 },
  nav: { display: 'flex', gap: '0.3rem', flex: 1, flexWrap: 'wrap' },
  navItem: { padding: '0.5rem 0.9rem', borderRadius: 'var(--radius-sm)', fontSize: '0.85rem', color: 'rgba(255,255,255,0.75)', textDecoration: 'none' },
  navItemActivo: { background: 'rgba(255,255,255,0.12)', color: '#fff' },
  volver: { fontSize: '0.8rem', color: 'var(--oro-500)', alignSelf: 'center', textDecoration: 'none' },
  botonSalir: { background: 'transparent', border: '1px solid rgba(255,255,255,0.3)', color: '#fff', padding: '0.4rem 0.9rem', borderRadius: 'var(--radius-sm)', fontSize: '0.8rem' },
  contenido: { padding: '2rem 2.4rem' },
};
