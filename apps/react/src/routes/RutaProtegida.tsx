import { Navigate, Outlet } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';

export function RutaProtegida() {
  const { estaAutenticado, cargando } = useAuth();

  if (cargando) return <div className="pantalla-carga">Cargando...</div>;
  if (!estaAutenticado) return <Navigate to="/login" replace />;

  return <Outlet />;
}

export function RutaAdmin() {
  const { usuario, cargando, estaAutenticado } = useAuth();

  if (cargando) return <div className="pantalla-carga">Cargando...</div>;
  if (!estaAutenticado) return <Navigate to="/login" replace />;
  if (!usuario?.es_admin_fidelidad) return <Navigate to="/" replace />;

  return <Outlet />;
}
