import { createContext, useContext, useEffect, useState, ReactNode } from 'react';

export type TemaVisual = 'clasico' | 'glass' | 'bento' | 'brutal';

export const TEMAS: { id: TemaVisual; nombre: string; descripcion: string }[] = [
  {
    id: 'clasico',
    nombre: 'Clásico',
    descripcion: 'El diseño original del programa: tarjetas planas, cálido y sobrio.',
  },
  {
    id: 'glass',
    nombre: 'Glassmorfismo',
    descripcion: 'Fondo con gradiente vivo y tarjetas de vidrio esmerilado translúcido.',
  },
  {
    id: 'bento',
    nombre: 'Bento grid',
    descripcion: 'Bloques compactos en cuadrícula con acentos de marca por celda.',
  },
  {
    id: 'brutal',
    nombre: 'Neobrutalismo',
    descripcion: 'Bordes negros gruesos y sombra dura desplazada, sin sutilezas.',
  },
];

const CLAVE_STORAGE = 'fidelidad_theme';

interface ThemeContextType {
  tema: TemaVisual;
  setTema: (tema: TemaVisual) => void;
}

const ThemeContext = createContext<ThemeContextType | undefined>(undefined);

function leerTemaGuardado(): TemaVisual {
  if (typeof window === 'undefined') return 'clasico';
  const guardado = window.localStorage.getItem(CLAVE_STORAGE);
  if (guardado === 'glass' || guardado === 'bento' || guardado === 'brutal' || guardado === 'clasico') {
    return guardado;
  }
  return 'clasico';
}

export function ThemeProvider({ children }: { children: ReactNode }) {
  const [tema, setTemaState] = useState<TemaVisual>(leerTemaGuardado);

  useEffect(() => {
    if (tema === 'clasico') {
      document.documentElement.removeAttribute('data-theme');
    } else {
      document.documentElement.setAttribute('data-theme', tema);
    }
  }, [tema]);

  function setTema(nuevo: TemaVisual) {
    window.localStorage.setItem(CLAVE_STORAGE, nuevo);
    setTemaState(nuevo);
  }

  return <ThemeContext.Provider value={{ tema, setTema }}>{children}</ThemeContext.Provider>;
}

export function useTema() {
  const ctx = useContext(ThemeContext);
  if (!ctx) throw new Error('useTema debe usarse dentro de <ThemeProvider>');
  return ctx;
}
