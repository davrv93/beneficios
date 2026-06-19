import { useState, FormEvent } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import ParticleField from '../components/ParticleField';

export default function Login() {
  const { login } = useAuth();
  const navigate = useNavigate();
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [enviando, setEnviando] = useState(false);

  async function manejarSubmit(e: FormEvent) {
    e.preventDefault();
    setError('');
    setEnviando(true);
    try {
      await login(username, password);
      navigate('/');
    } catch (err: any) {
      setError(err?.response?.data?.message || err?.response?.data?.detalle || 'Usuario o contraseña incorrectos.');
    } finally {
      setEnviando(false);
    }
  }

  return (
    <div style={estilos.contenedor}>
      {/* Hoja de estilos local: keyframes de la secuencia de entrada y
          el glow ambiental. Vive aquí (no en tokens.css global) porque
          es una coreografía específica de esta pantalla. */}
      <style>{`
        @keyframes login-fade-up {
          from { opacity: 0; transform: translateY(22px); }
          to   { opacity: 1; transform: translateY(0); }
        }
        @keyframes login-fade-in {
          from { opacity: 0; }
          to   { opacity: 1; }
        }
        @keyframes login-aurora-derivar {
          0%   { transform: translate(-6%, -4%) scale(1); }
          50%  { transform: translate(4%, 5%) scale(1.08); }
          100% { transform: translate(-6%, -4%) scale(1); }
        }
        .login-secuencia > * {
          opacity: 0;
          animation: login-fade-up 0.85s cubic-bezier(0.16, 1, 0.3, 1) forwards;
        }
        .login-secuencia > *:nth-child(1) { animation-delay: 0.05s; }
        .login-secuencia > *:nth-child(2) { animation-delay: 0.18s; }
        .login-secuencia > *:nth-child(3) { animation-delay: 0.30s; }
        .login-panel-derecho-secuencia {
          opacity: 0;
          animation: login-fade-up 0.9s cubic-bezier(0.16, 1, 0.3, 1) forwards;
          animation-delay: 0.25s;
        }
        .login-aurora {
          animation: login-aurora-derivar 16s ease-in-out infinite;
        }
        .login-canvas-wrap {
          animation: login-fade-in 1.6s ease-out forwards;
        }
        @media (prefers-reduced-motion: reduce) {
          .login-secuencia > *,
          .login-panel-derecho-secuencia,
          .login-aurora,
          .login-canvas-wrap {
            animation: none !important;
            opacity: 1 !important;
            transform: none !important;
          }
        }
      `}</style>

      <div style={estilos.panelIzquierdo}>
        <div style={estilos.aurora1} className="login-aurora" />
        <div style={{ ...estilos.aurora2, animationDelay: '-8s' }} className="login-aurora" />

        <div className="login-canvas-wrap" style={estilos.canvasWrap}>
          <ParticleField colorRgb="255, 255, 255" cantidad={80} />
        </div>

        <div style={estilos.contenidoIzquierdo} className="login-secuencia">
          <span style={estilos.eyebrow}>Universidad Peruana Unión</span>
          <h1 style={estilos.titulo}>Tu fidelidad,<br />con propósito.</h1>
          <p style={estilos.subtitulo}>
            Acumula puntos en cada compra dentro del campus y canjéalos por
            beneficios reales: bienestar NEWSTART, útiles, tecnología y más.
          </p>
        </div>
      </div>

      <div style={estilos.panelDerecho}>
        <form onSubmit={manejarSubmit} style={estilos.formulario} className="login-panel-derecho-secuencia">
          <h2 style={estilos.formTitulo}>Ingresa a tu cuenta</h2>

          <label style={estilos.label}>
            Código UPeU o usuario
            <input
              style={estilos.input}
              value={username}
              onChange={(e) => setUsername(e.target.value)}
              placeholder="jperez"
              required
            />
          </label>

          <label style={estilos.label}>
            Contraseña
            <input
              style={estilos.input}
              type="password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="••••••••"
              required
            />
          </label>

          {error && <p style={estilos.error}>{error}</p>}

          <button type="submit" style={estilos.boton} disabled={enviando}>
            {enviando ? 'Ingresando...' : 'Ingresar'}
          </button>

          <p style={estilos.ayuda}>
            Usuario de prueba: <strong>jperez</strong> / clave: <strong>Upeu2026!</strong>
          </p>
        </form>
      </div>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  contenedor: {
    minHeight: '100vh',
    display: 'grid',
    gridTemplateColumns: '1fr 1fr',
  },
  panelIzquierdo: {
    position: 'relative',
    overflow: 'hidden',
    background: 'linear-gradient(160deg, var(--verde-700), var(--verde-600))',
    color: '#fff',
    display: 'flex',
    flexDirection: 'column',
    justifyContent: 'center',
    padding: '5vw',
  },
  aurora1: {
    position: 'absolute',
    top: '-15%',
    left: '-10%',
    width: '60%',
    height: '60%',
    borderRadius: '50%',
    background: 'radial-gradient(circle, rgba(199,154,61,0.35), transparent 70%)',
    filter: 'blur(40px)',
    pointerEvents: 'none',
  },
  aurora2: {
    position: 'absolute',
    bottom: '-20%',
    right: '-10%',
    width: '55%',
    height: '55%',
    borderRadius: '50%',
    background: 'radial-gradient(circle, rgba(255,255,255,0.18), transparent 70%)',
    filter: 'blur(50px)',
    pointerEvents: 'none',
  },
  canvasWrap: {
    position: 'absolute',
    inset: 0,
  },
  contenidoIzquierdo: {
    position: 'relative',
    zIndex: 1,
  },
  eyebrow: {
    fontFamily: 'var(--font-body)',
    fontSize: '0.8rem',
    letterSpacing: '0.12em',
    textTransform: 'uppercase',
    opacity: 0.85,
    marginBottom: '1.2rem',
  },
  titulo: {
    fontSize: 'clamp(2.2rem, 4vw, 3.4rem)',
    lineHeight: 1.08,
    color: '#fff',
    marginBottom: '1.4rem',
  },
  subtitulo: {
    fontSize: '1.05rem',
    lineHeight: 1.6,
    maxWidth: 420,
    opacity: 0.92,
  },
  panelDerecho: {
    display: 'flex',
    alignItems: 'center',
    justifyContent: 'center',
    background: 'var(--page-bg)',
    padding: '5vw',
  },
  formulario: {
    width: '100%',
    maxWidth: 380,
    display: 'flex',
    flexDirection: 'column',
    gap: '1.1rem',
  },
  formTitulo: { marginBottom: '0.5rem' },
  label: {
    display: 'flex',
    flexDirection: 'column',
    gap: '0.4rem',
    fontSize: '0.85rem',
    color: 'var(--tierra-700)',
    fontWeight: 600,
  },
  input: {
    padding: '0.75rem 0.9rem',
    borderRadius: 'var(--radius-sm)',
    border: '1px solid var(--crema-300)',
    fontSize: '1rem',
    fontFamily: 'var(--font-body)',
    background: '#fff',
    transition: 'border-color 0.15s ease, box-shadow 0.15s ease',
  },
  boton: {
    marginTop: '0.5rem',
    padding: '0.85rem',
    background: 'var(--verde-600)',
    color: '#fff',
    border: 'none',
    borderRadius: 'var(--radius-sm)',
    fontWeight: 600,
    fontSize: '1rem',
    transition: 'transform 0.12s ease, opacity 0.12s ease',
  },
  error: { color: 'var(--terracota-500)', fontSize: '0.85rem', margin: 0 },
  ayuda: { fontSize: '0.78rem', color: 'var(--tierra-400)', textAlign: 'center', marginTop: '0.5rem' },
};
