import { NavLink, Outlet } from 'react-router-dom';
import { useAuth } from '../../context/AuthContext';

const items = [
  { to: '/', label: 'Billetera', icon: '◆' },
  { to: '/catalogo', label: 'Catálogo', icon: '◇' },
  { to: '/mis-cupones', label: 'Mis cupones', icon: '▣' },
  { to: '/logros', label: 'Logros y nivel', icon: '★' },
  { to: '/notificaciones', label: 'Notificaciones', icon: '●' },
];

export default function LayoutUsuario() {
  const { usuario, logout } = useAuth();

  return (
    <div style={estilos.contenedor}>
      <aside style={estilos.sidebar}>
        <div style={estilos.marca}>
          <span style={estilos.marcaIcono}>◆</span>
          <div>
            <strong style={estilos.marcaNombre}>UPeU Fidelidad</strong>
            <div style={estilos.marcaSub}>Programa de Beneficios</div>
          </div>
        </div>

        <nav style={estilos.nav}>
          {items.map((item) => (
            <NavLink
              key={item.to}
              to={item.to}
              end={item.to === '/'}
              style={({ isActive }) => ({
                ...estilos.navItem,
                ...(isActive ? estilos.navItemActivo : {}),
              })}
            >
              <span aria-hidden style={{ marginRight: 10 }}>{item.icon}</span>
              {item.label}
            </NavLink>
          ))}

          {usuario?.es_admin_fidelidad && (
            <NavLink to="/admin" style={estilos.navItemAdmin}>
              ⚙ Panel administrador
            </NavLink>
          )}
        </nav>

        <div style={estilos.usuarioBox}>
          <div style={estilos.avatar}>{usuario?.nombres?.[0] ?? 'U'}</div>
          <div style={{ flex: 1, minWidth: 0 }}>
            <div style={estilos.usuarioNombre}>{usuario?.nombres} {usuario?.apellidos}</div>
            <div style={estilos.usuarioCodigo}>{usuario?.codigo_upeu}</div>
          </div>
          <button onClick={logout} style={estilos.botonSalir} aria-label="Cerrar sesión">⏻</button>
        </div>
      </aside>

      <main style={estilos.contenido}>
        <Outlet />
      </main>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  contenedor: { display: 'grid', gridTemplateColumns: '260px 1fr', minHeight: '100vh' },
  sidebar: {
    background: 'var(--sidebar-bg)',
    color: '#fff',
    display: 'flex',
    flexDirection: 'column',
    padding: '1.6rem 1.2rem',
    position: 'sticky',
    top: 0,
    height: '100vh',
  },
  marca: { display: 'flex', alignItems: 'center', gap: 10, marginBottom: '2.2rem', padding: '0 0.4rem' },
  marcaIcono: { fontSize: '1.4rem', color: 'var(--oro-500)' },
  marcaNombre: { fontFamily: 'var(--font-display)', fontSize: '1.05rem', display: 'block' },
  marcaSub: { fontSize: '0.72rem', opacity: 0.75 },
  nav: { display: 'flex', flexDirection: 'column', gap: '0.3rem', flex: 1 },
  navItem: {
    padding: '0.7rem 0.9rem',
    borderRadius: 'var(--radius-sm)',
    color: 'rgba(255,255,255,0.85)',
    fontSize: '0.92rem',
    fontWeight: 500,
  },
  navItemActivo: { background: 'rgba(255,255,255,0.14)', color: '#fff' },
  navItemAdmin: {
    marginTop: '1rem',
    padding: '0.7rem 0.9rem',
    borderRadius: 'var(--radius-sm)',
    color: 'var(--oro-500)',
    fontSize: '0.88rem',
    fontWeight: 600,
    border: '1px dashed rgba(199,154,61,0.5)',
  },
  usuarioBox: {
    display: 'flex',
    alignItems: 'center',
    gap: 10,
    paddingTop: '1rem',
    borderTop: '1px solid rgba(255,255,255,0.12)',
  },
  avatar: {
    width: 36, height: 36, borderRadius: '50%',
    background: 'var(--oro-500)', color: 'var(--tierra-900)',
    display: 'flex', alignItems: 'center', justifyContent: 'center',
    fontWeight: 700, flexShrink: 0,
  },
  usuarioNombre: { fontSize: '0.85rem', fontWeight: 600, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' },
  usuarioCodigo: { fontSize: '0.72rem', opacity: 0.7 },
  botonSalir: { background: 'transparent', border: 'none', color: '#fff', fontSize: '1.1rem', opacity: 0.7 },
  contenido: { padding: '2.4rem 3vw', background: 'var(--page-bg)' },
};
