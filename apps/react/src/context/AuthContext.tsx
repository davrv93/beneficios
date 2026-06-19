import { createContext, useContext, useEffect, useState, ReactNode } from 'react';
import api from '../services/api';
import { conectarSocket, desconectarSocket } from '../services/socket';

interface UsuarioFidelidad {
  id: number;
  codigo_upeu: string;
  username: string;
  email: string;
  nombres: string;
  apellidos: string;
  tipo_usuario: string;
  sede: string;
  es_admin_fidelidad: boolean;
}

interface AuthContextType {
  usuario: UsuarioFidelidad | null;
  cargando: boolean;
  login: (username: string, password: string) => Promise<void>;
  logout: () => void;
  estaAutenticado: boolean;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [usuario, setUsuario] = useState<UsuarioFidelidad | null>(null);
  const [cargando, setCargando] = useState(true);

  async function cargarPerfil() {
    try {
      const token = localStorage.getItem('fidelidad_access_token');
      if (!token) {
        setCargando(false);
        return;
      }
      const { data } = await api.get('/auth/me');
      setUsuario(data.usuario);
      conectarSocket();
    } catch {
      localStorage.removeItem('fidelidad_access_token');
      localStorage.removeItem('fidelidad_refresh_token');
      setUsuario(null);
    } finally {
      setCargando(false);
    }
  }

  useEffect(() => {
    cargarPerfil();
    return () => desconectarSocket();
  }, []);

  async function login(username: string, password: string) {
    localStorage.removeItem('fidelidad_access_token');
    localStorage.removeItem('fidelidad_refresh_token');
    setUsuario(null);

    const { data } = await api.post('/auth/login', { username, password });
    localStorage.setItem('fidelidad_access_token', data.access_token);
    localStorage.setItem('fidelidad_refresh_token', data.refresh_token);

    const perfil = await api.get('/auth/me');
    setUsuario(perfil.data.usuario);
    conectarSocket();
  }

  function logout() {
    localStorage.removeItem('fidelidad_access_token');
    localStorage.removeItem('fidelidad_refresh_token');
    desconectarSocket();
    setUsuario(null);
    window.location.href = '/login';
  }

  return (
    <AuthContext.Provider value={{ usuario, cargando, login, logout, estaAutenticado: !!usuario }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth debe usarse dentro de AuthProvider');
  return ctx;
}
