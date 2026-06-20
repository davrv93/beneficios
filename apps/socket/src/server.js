/**
 * UPeU Fidelidad — Servicio de tiempo real (Socket.IO + polling fallback)
 * ------------------------------------------------------------------------
 * Responsabilidades:
 *  1. Aceptar conexiones de clientes (web/Flutter) autenticadas con el
 *     mismo access_token OAuth2 emitido por Django, validándolo vía
 *     introspección (con caché en memoria corta para no saturar a Django).
 *  2. Unir a cada socket a su sala personal `usuario:{id}` y, si es
 *     admin, también a la sala `admins`.
 *  3. Exponer POST /internal/emit (protegido con SOCKET_EMIT_TOKEN) para
 *     que Laravel empuje eventos en tiempo real sin mantener conexiones
 *     websocket persistentes él mismo.
 *  4. Soportar explícitamente transporte ['websocket', 'polling'] para
 *     clientes detrás de proxies/redes restrictivas (requisito: "polling!!").
 *  5. Usar el adaptador de Redis para que, si se escala a múltiples
 *     instancias del servicio socket, los `io.to(room).emit()` lleguen
 *     a todos los procesos (clustering horizontal opcional).
 */
require('dotenv').config();

const express = require('express');
const http = require('http');
const cors = require('cors');
const axios = require('axios');
const { Server } = require('socket.io');
const { createClient } = require('redis');
const { createAdapter } = require('@socket.io/redis-adapter');
const logger = require('./logger');

const PORT = process.env.PORT || 39600;
const CORS_ORIGIN = process.env.CORS_ORIGIN || '*';
const OAUTH_INTROSPECTION_URL = process.env.OAUTH_INTROSPECTION_URL || 'http://django-oauth:8000/o/introspect/';
const SOCKET_EMIT_TOKEN = process.env.SOCKET_EMIT_TOKEN || 'change_me_socket_token';
const OAUTH_LARAVEL_CLIENT_ID = process.env.OAUTH_LARAVEL_CLIENT_ID || 'laravel-fidelidad-client';
const OAUTH_LARAVEL_CLIENT_SECRET = process.env.OAUTH_LARAVEL_CLIENT_SECRET || 'laravel-fidelidad-secret-dev-change-me';

const app = express();
app.use(cors({ origin: CORS_ORIGIN, credentials: true }));
app.use(express.json());

const server = http.createServer(app);

const io = new Server(server, {
  cors: { origin: CORS_ORIGIN, methods: ['GET', 'POST'], credentials: true },
  // Soporte explícito de polling como respaldo además de websocket.
  transports: ['websocket', 'polling'],
  pingInterval: 25000,
  pingTimeout: 20000,
});

// ── Caché simple de introspección en memoria (TTL corto) ──────────────────
const tokenCache = new Map(); // token -> { claims, expiresAt }
const TOKEN_CACHE_TTL_MS = 30 * 1000;

async function introspectToken(token) {
  const cached = tokenCache.get(token);
  if (cached && cached.expiresAt > Date.now()) {
    return cached.claims;
  }

  try {
    const params = new URLSearchParams({ token });
    const response = await axios.post(OAUTH_INTROSPECTION_URL, params, {
      auth: { username: OAUTH_LARAVEL_CLIENT_ID, password: OAUTH_LARAVEL_CLIENT_SECRET },
      timeout: 5000,
    });

    const claims = response.data;
    tokenCache.set(token, { claims, expiresAt: Date.now() + TOKEN_CACHE_TTL_MS });
    return claims;
  } catch (err) {
    logger.warn(`Fallo de introspección OAuth: ${err.message}`);
    return { active: false };
  }
}

// ── Middleware de autenticación de sockets ─────────────────────────────────
io.use(async (socket, next) => {
  const token = socket.handshake.auth?.token || socket.handshake.query?.token;

  if (!token) {
    return next(new Error('No se proporcionó token de autenticación.'));
  }

  const claims = await introspectToken(token);

  if (!claims || !claims.active) {
    return next(new Error('Token inválido o expirado.'));
  }

  socket.data.usuarioId = claims.sub;
  socket.data.codigoUpeu = claims.codigo_upeu;
  socket.data.tipoUsuario = claims.tipo_usuario;
  socket.data.esAdmin = claims.tipo_usuario === 'colaborador';

  next();
});

io.on('connection', (socket) => {
  const { usuarioId, codigoUpeu, esAdmin } = socket.data;

  socket.join(`usuario:${usuarioId}`);
  if (esAdmin) {
    socket.join('admins');
  }

  logger.info(`Socket conectado: usuario=${usuarioId} codigo=${codigoUpeu} admin=${esAdmin} id=${socket.id}`);

  socket.emit('connection:ack', {
    message: 'Conectado al servicio de tiempo real de Fidelidad UPeU.',
    usuario_id: usuarioId,
    salas: esAdmin ? [`usuario:${usuarioId}`, 'admins'] : [`usuario:${usuarioId}`],
  });

  // Heartbeat manual (además del ping/pong nativo) para que el cliente
  // pueda detectar reconexiones y disparar su polling de respaldo si
  // el socket lleva demasiado tiempo sin responder.
  socket.on('heartbeat', () => {
    socket.emit('heartbeat:ack', { timestamp: new Date().toISOString() });
  });

  socket.on('disconnect', (reason) => {
    logger.info(`Socket desconectado: usuario=${usuarioId} id=${socket.id} razon=${reason}`);
  });
});

// ── Endpoint interno usado por Laravel para emitir eventos ────────────────
function verificarTokenInterno(req, res, next) {
  const auth = req.headers.authorization || '';
  const token = auth.startsWith('Bearer ') ? auth.slice(7) : null;

  if (!token || token !== SOCKET_EMIT_TOKEN) {
    return res.status(401).json({ message: 'Token interno inválido.' });
  }
  next();
}

/**
 * POST /internal/emit
 * body: { room: "usuario:123" | "admins", event: "wallet:saldo_actualizado", payload: {...} }
 */
app.post('/internal/emit', verificarTokenInterno, (req, res) => {
  const { room, event, payload } = req.body || {};

  if (!room || !event) {
    return res.status(422).json({ message: 'room y event son requeridos.' });
  }

  io.to(room).emit(event, payload || {});
  logger.info(`Evento emitido: room=${room} event=${event}`);

  return res.json({ message: 'Evento emitido.', room, event });
});

app.get('/health', (req, res) => {
  res.json({ status: 'ok', service: 'socket-fidelidad', sockets_conectados: io.engine.clientsCount });
});

// ── Adaptador Redis (permite escalar horizontalmente el servicio socket) ──
async function iniciarConRedis() {
  const redisHost = process.env.REDIS_HOST || 'redis';
  const redisPort = process.env.REDIS_PORT || 6379;
  const redisPassword = process.env.REDIS_PASSWORD || '';

  const pubClient = createClient({ url: `redis://:${redisPassword}@${redisHost}:${redisPort}` });
  const subClient = pubClient.duplicate();

  try {
    await pubClient.connect();
    await subClient.connect();
    io.adapter(createAdapter(pubClient, subClient));
    logger.info('Adaptador Redis conectado correctamente. Socket.IO listo para escalar horizontalmente.');
  } catch (err) {
    logger.warn(`No se pudo conectar el adaptador Redis (modo single-instance sin clustering): ${err.message}`);
  }

  server.listen(PORT, () => {
    logger.info(`Servicio Socket.IO escuchando en el puerto ${PORT}`);
  });
}

iniciarConRedis();

process.on('SIGTERM', () => {
  logger.info('SIGTERM recibido, cerrando servidor socket...');
  server.close(() => process.exit(0));
});
