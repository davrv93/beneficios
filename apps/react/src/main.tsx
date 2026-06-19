import React from 'react';
import ReactDOM from 'react-dom/client';
import App from './App';
import { ThemeProvider } from './context/ThemeContext';
import './styles/tokens.css';

// Aplica el tema guardado antes del primer render para evitar un
// parpadeo del tema "clásico" al recargar la página.
const temaGuardado = window.localStorage.getItem('fidelidad_theme');
if (temaGuardado && temaGuardado !== 'clasico') {
  document.documentElement.setAttribute('data-theme', temaGuardado);
}

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <ThemeProvider>
      <App />
    </ThemeProvider>
  </React.StrictMode>
);
