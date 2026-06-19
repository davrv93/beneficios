import { useEffect, useState } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { QRCodeSVG } from 'qrcode.react';
import api from '../../services/api';

interface Beneficio {
  id: number;
  nombre: string;
  descripcion: string;
  puntos_requeridos: number;
  modo_canje: string;
  precio_efectivo_complemento: string;
  tipo: string;
}

export default function Canjear() {
  const { id } = useParams();
  const navigate = useNavigate();
  const [beneficio, setBeneficio] = useState<Beneficio | null>(null);
  const [requiere2fa, setRequiere2fa] = useState(false);
  const [codigo2fa, setCodigo2fa] = useState('');
  const [mensaje, setMensaje] = useState('');
  const [procesando, setProcesando] = useState(false);
  const [exito, setExito] = useState<{ codigo_canje: string; qr_payload: string | null } | null>(null);

  useEffect(() => {
    api.get(`/catalog/beneficios/${id}`).then(({ data }) => setBeneficio(data));
  }, [id]);

  async function confirmarCanje(codigoConfirmacion?: string) {
    setProcesando(true);
    setMensaje('');
    try {
      const { data } = await api.post('/redemption/canjear', {
        beneficio_id: Number(id),
        confirmacion_2fa_codigo: codigoConfirmacion,
      });
      setExito({ codigo_canje: data.canje.codigo_canje, qr_payload: data.canje.qr_payload ?? null });
    } catch (err: any) {
      if (err.response?.status === 428) {
        setRequiere2fa(true);
        setMensaje('Este canje requiere confirmación de seguridad. Solicita tu código.');
      } else {
        setMensaje(err.response?.data?.message || 'No se pudo procesar el canje.');
      }
    } finally {
      setProcesando(false);
    }
  }

  async function solicitarCodigo() {
    await api.post('/redemption/2fa/solicitar');
    setMensaje('Código enviado. Revisa tus notificaciones.');
  }

  if (!beneficio) return <p>Cargando beneficio...</p>;

  if (exito) {
    return (
      <div style={estilos.exitoBox} className="superficie-tema">
        <h2>¡Canje confirmado! 🎉</h2>
        <p>Tu código de canje es:</p>
        <div style={estilos.codigo}>{exito.codigo_canje}</div>
        {exito.qr_payload && (
          <>
            <div style={estilos.qrWrap}>
              <QRCodeSVG value={exito.qr_payload} size={200} level="M" includeMargin />
            </div>
            <p style={estilos.qrAyuda}>Disponible sin conexión — muéstralo al comercio para validar tu cupón.</p>
          </>
        )}
        <button style={estilos.boton} onClick={() => navigate('/mis-cupones')}>Ver mis cupones</button>
      </div>
    );
  }

  return (
    <div style={estilos.contenedor} className="superficie-tema">
      <h1 style={{ fontSize: '1.8rem', marginBottom: '0.4rem' }}>{beneficio.nombre}</h1>
      <p style={{ color: 'var(--tierra-700)', marginBottom: '1.4rem' }}>{beneficio.descripcion}</p>

      <div style={estilos.resumen}>
        <span>Costo en puntos</span>
        <strong>{beneficio.puntos_requeridos.toLocaleString('es-PE')} pts</strong>
      </div>
      {beneficio.modo_canje === 'mixto' && (
        <div style={estilos.resumen}>
          <span>Complemento en efectivo</span>
          <strong>S/ {beneficio.precio_efectivo_complemento}</strong>
        </div>
      )}

      {requiere2fa && (
        <div style={estilos.box2fa}>
          <p>Este canje es de alto valor y requiere confirmación de seguridad.</p>
          <button onClick={solicitarCodigo} style={estilos.botonSecundario}>Solicitar código</button>
          <input
            placeholder="Código de 6 dígitos"
            value={codigo2fa}
            onChange={(e) => setCodigo2fa(e.target.value)}
            style={estilos.input2fa}
          />
        </div>
      )}

      {mensaje && <p style={estilos.mensaje}>{mensaje}</p>}

      <button
        style={estilos.boton}
        disabled={procesando}
        onClick={() => confirmarCanje(requiere2fa ? codigo2fa : undefined)}
      >
        {procesando ? 'Procesando...' : 'Confirmar canje'}
      </button>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  contenedor: { maxWidth: 480, padding: '2rem' },
  resumen: { display: 'flex', justifyContent: 'space-between', padding: '0.8rem 0', borderBottom: '1px solid var(--crema-300)' },
  box2fa: { background: 'var(--terracota-100)', padding: '1rem', borderRadius: 'var(--radius-sm)', margin: '1.2rem 0', display: 'flex', flexDirection: 'column', gap: '0.6rem' },
  input2fa: { padding: '0.6rem', borderRadius: 'var(--radius-sm)', border: '1px solid var(--crema-300)' },
  mensaje: { color: 'var(--terracota-500)', fontSize: '0.88rem' },
  boton: { marginTop: '1.4rem', width: '100%', padding: '0.85rem', background: 'var(--verde-600)', color: '#fff', border: 'none', borderRadius: 'var(--radius-sm)', fontWeight: 600 },
  botonSecundario: { padding: '0.5rem 0.9rem', background: 'var(--oro-500)', color: '#fff', border: 'none', borderRadius: 'var(--radius-sm)', fontSize: '0.82rem', alignSelf: 'flex-start' },
  exitoBox: { maxWidth: 480, textAlign: 'center', padding: '2.4rem' },
  codigo: { fontFamily: 'var(--font-display)', fontSize: '1.6rem', fontWeight: 700, color: 'var(--verde-600)', margin: '1rem 0' },
  qrWrap: { background: '#fff', padding: 14, borderRadius: 10, display: 'inline-flex', margin: '0.6rem 0' },
  qrAyuda: { fontSize: '0.78rem', color: 'var(--tierra-400)' },
};
