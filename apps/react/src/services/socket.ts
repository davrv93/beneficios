import { io, Socket } from 'socket.io-client';

const SOCKET_URL = import.meta.env.VITE_SOCKET_URL || '/socket.io';

let socket: Socket | null = null;

/**
 * Crea (o reutiliza) la conexión Socket.IO autenticada con el access_token
 * actual. Se configura con transportes ['websocket','polling'] para que,
 * si el websocket falla (proxy/firewall restrictivo), el cliente caiga
 * automáticamente a long-polling sin que el usuario lo note.
 */
export function conectarSocket(): Socket {
  const token = localStorage.getItem('fidelidad_access_token');

  if (socket && socket.connected) {
    return socket;
  }

  socket = io('/', {
    path: SOCKET_URL,
    auth: { token },
    transports: ['websocket', 'polling'],
    reconnection: true,
    reconnectionAttempts: Infinity,
    reconnectionDelay: 1000,
    reconnectionDelayMax: 5000,
  });

  return socket;
}

export function desconectarSocket(): void {
  socket?.disconnect();
  socket = null;
}

export function obtenerSocket(): Socket | null {
  return socket;
}
