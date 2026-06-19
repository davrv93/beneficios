import { useEffect, useRef, useState, useCallback } from 'react';
import api from '../services/api';
import { conectarSocket } from '../services/socket';

interface SaldoWallet {
  saldo_actual: number;
  puntos_acumulados_total: number;
  puntos_canjeados_total: number;
  puntos_expirados_total: number;
  proximos_a_vencer: Array<{ puntos: number; fecha_expiracion: string; dias_restantes: number }>;
  nivel: Record<string, unknown>;
}

const POLLING_INTERVAL_MS = 30000; // 30s: respaldo si el socket se cae o tarda en reconectar.

/**
 * Combina dos fuentes de verdad para el saldo de la billetera:
 *  1. Socket.IO ('wallet:saldo_actualizado') -> actualización instantánea
 *     apenas Laravel acredita/consume puntos.
 *  2. Polling cada 30s -> red de seguridad si el socket se desconectó
 *     (red restrictiva, proxy, app en segundo plano, etc), asegurando
 *     que el saldo mostrado nunca quede desactualizado por mucho tiempo.
 */
export function useWallet() {
  const [wallet, setWallet] = useState<SaldoWallet | null>(null);
  const [cargando, setCargando] = useState(true);
  const pollingRef = useRef<ReturnType<typeof setInterval> | null>(null);

  const cargarWallet = useCallback(async () => {
    try {
      const { data } = await api.get<SaldoWallet>('/wallet');
      setWallet(data);
    } catch (err) {
      console.error('Error cargando billetera', err);
    } finally {
      setCargando(false);
    }
  }, []);

  useEffect(() => {
    cargarWallet();

    const socket = conectarSocket();

    const onSaldoActualizado = () => {
      // Ante cualquier movimiento, se re-consulta el endpoint completo
      // (incluye próximos a vencer y nivel) en lugar de confiar solo
      // en el delta del evento, para mantener consistencia total.
      cargarWallet();
    };

    socket.on('wallet:saldo_actualizado', onSaldoActualizado);
    socket.on('canje:confirmado', onSaldoActualizado);

    pollingRef.current = setInterval(cargarWallet, POLLING_INTERVAL_MS);

    return () => {
      socket.off('wallet:saldo_actualizado', onSaldoActualizado);
      socket.off('canje:confirmado', onSaldoActualizado);
      if (pollingRef.current) clearInterval(pollingRef.current);
    };
  }, [cargarWallet]);

  return { wallet, cargando, refrescar: cargarWallet };
}
