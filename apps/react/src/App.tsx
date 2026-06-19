import { BrowserRouter, Routes, Route } from 'react-router-dom';
import { AuthProvider } from './context/AuthContext';
import { RutaProtegida, RutaAdmin } from './routes/RutaProtegida';

import Login from './pages/Login';
import LayoutUsuario from './components/layout/LayoutUsuario';
import Wallet from './pages/user/Wallet';
import Catalogo from './pages/user/Catalogo';
import Canjear from './pages/user/Canjear';
import MisCupones from './pages/user/MisCupones';
import Logros from './pages/user/Logros';
import Notificaciones from './pages/user/Notificaciones';

import LayoutAdmin from './components/layout/LayoutAdmin';
import DashboardAdmin from './pages/admin/DashboardAdmin';
import CatalogoAdmin from './pages/admin/CatalogoAdmin';
import ReglasAdmin from './pages/admin/ReglasAdmin';
import ActividadesPuntosAdmin from './pages/admin/ActividadesPuntosAdmin';
import FraudeAdmin from './pages/admin/FraudeAdmin';
import SegmentosAdmin from './pages/admin/SegmentosAdmin';
import TemaAdmin from './pages/admin/TemaAdmin';
import IdentityImportAdmin from './pages/admin/IdentityImportAdmin';

export default function App() {
  return (
    <BrowserRouter>
      <AuthProvider>
        <Routes>
          <Route path="/login" element={<Login />} />

          <Route element={<RutaProtegida />}>
            <Route element={<LayoutUsuario />}>
              <Route path="/" element={<Wallet />} />
              <Route path="/catalogo" element={<Catalogo />} />
              <Route path="/canjear/:id" element={<Canjear />} />
              <Route path="/mis-cupones" element={<MisCupones />} />
              <Route path="/logros" element={<Logros />} />
              <Route path="/notificaciones" element={<Notificaciones />} />
            </Route>
          </Route>

          <Route element={<RutaAdmin />}>
            <Route path="/admin" element={<LayoutAdmin />}>
              <Route index element={<DashboardAdmin />} />
              <Route path="catalogo" element={<CatalogoAdmin />} />
              <Route path="reglas" element={<ReglasAdmin />} />
              <Route path="catalog" element={<CatalogoAdmin />} />
              <Route path="beneficios" element={<CatalogoAdmin />} />
              <Route path="acciones-puntos" element={<ActividadesPuntosAdmin />} />
              <Route path="actividades" element={<ActividadesPuntosAdmin />} />
              <Route path="fraude" element={<FraudeAdmin />} />
              <Route path="segmentos" element={<SegmentosAdmin />} />
              <Route path="apariencia" element={<TemaAdmin />} />
              <Route path="importacion-identidad" element={<IdentityImportAdmin />} />
              <Route path="identity-import" element={<IdentityImportAdmin />} />
              <Route path="importacion" element={<IdentityImportAdmin />} />
              <Route path="importar-personas" element={<IdentityImportAdmin />} />
              <Route path="importar-usuarios" element={<IdentityImportAdmin />} />
            </Route>
          </Route>
        </Routes>
      </AuthProvider>
    </BrowserRouter>
  );
}
