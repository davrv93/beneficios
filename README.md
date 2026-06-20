# UPeU Fidelidad — Programa de Puntos y Beneficios

Plataforma de fidelización para la Universidad Peruana Unión: billetera
de puntos en tiempo real, catálogo de beneficios, motor de canje
flexible (puntos / mixto), gamificación por niveles, prevención de
fraude y panel administrador con analítica.

## Stack

| Componente          | Tecnología                                      | Puerto interno |
|----------------------|--------------------------------------------------|----------------|
| Autenticación        | Django 5 + django-oauth-toolkit (OAuth2)         | 8000           |
| API de negocio        | Laravel 8 / PHP 7.4                              | 80             |
| Tiempo real           | Node.js + Socket.IO (+ polling fallback)         | 39600          |
| Frontend web (SPA)     | React + Vite + TypeScript                        | 80 (nginx)     |
| App móvil              | Flutter (build local, no corre en Docker)        | —              |
| Base de datos          | PostgreSQL 16 (2 bases: negocio + OAuth)         | 5432           |
| Cache / colas / sockets| Redis 7                                          | 6379           |
| Proxy de entrada única | nginx                                            | 80             |

Todos los puertos publicados al host usan el rango **39000–39999**
("puertos alternos") para evitar colisión con otros proyectos locales.

## Arquitectura de autenticación

```
Cliente (web/móvil)
      │  POST /api/auth/login {username, password}
      ▼
   Laravel  ───(proxy)───►  Django /o/token/  (grant_type=password)
      │
      │  En cada request protegido:
      │  Authorization: Bearer <access_token>
      ▼
   Laravel  ───(introspección RFC 7662)───►  Django /o/introspect/
      │         (cacheado ~60s en Redis)
      ▼
  Resuelve/crea UsuarioFidelidad local → procesa el request
```

Django **nunca** es contactado directamente por el cliente para datos
de negocio; solo emite y valida tokens. Laravel es la única API que
los clientes consumen para todo lo demás.

## Levantar el proyecto

```bash
# 1. Clonar y entrar al proyecto
cd upeu-fidelidad

# 2. Levantar todo (copia .env.dev -> .env, construye, migra)
./scripts/dev-up.sh

# 3. Cargar datos de demo (usuarios UPeU, catálogo, niveles, misiones)
./scripts/seed.sh
```

### URLs (entorno DEV)

| Servicio                | URL                              |
|--------------------------|-----------------------------------|
| **Proxy unificado**      | http://localhost:39080            |
| Frontend React (directo) | http://localhost:39871            |
| Laravel — health check   | http://localhost:39080/api/health |
| Django admin             | http://localhost:39800/admin/     |
| Socket.IO — health check | http://localhost:39600/health     |
| PgAdmin                  | http://localhost:39433            |
| PostgreSQL               | localhost:39432                   |
| Redis                    | localhost:39379                   |

### Usuarios de demo

Clave para todos: **`Upeu2026!`**

| Usuario           | Tipo         | Notas                          |
|--------------------|--------------|----------------------------------|
| `jperez`           | Estudiante   | Nivel Oro, con historial de demo |
| `mgarcia`          | Estudiante   | Nivel Plata                      |
| `lrodriguez`       | Egresado     |                                  |
| `acondori`         | Colaborador  |                                  |
| `admin_fidelidad`  | Colaborador  | **Admin del panel** (`es_admin_fidelidad=true`) |

## Scripts disponibles

| Script                 | Qué hace                                                  |
|--------------------------|-------------------------------------------------------------|
| `./scripts/dev-up.sh`    | Levanta el stack completo en modo desarrollo                |
| `./scripts/prod-up.sh`   | Levanta el stack en modo producción (exige `.env` sin placeholders) |
| `./scripts/seed.sh`      | Carga usuarios, catálogo, niveles, misiones y datos demo      |
| `./scripts/logs.sh [servicio]` | Muestra logs en vivo (todos o de un servicio específico) |
| `./scripts/down.sh`      | Detiene el stack (conserva los datos)                        |
| `./scripts/reset.sh`     | **Borra todos los datos** y reconstruye desde cero            |

## App móvil (Flutter)

Flutter no corre dentro de Docker. Ver `apps/flutter/README.md` para
instrucciones de instalación y build, apuntando al backend levantado
por `docker compose`.

## Tiempo real: Socket.IO + Polling

Todas las pantallas que muestran datos en vivo (billetera, notificaciones,
dashboard admin) usan **ambas estrategias simultáneamente**:

1. **Socket.IO**: actualización instantánea apenas el backend procesa
   un evento (compra, canje, alerta de fraude).
2. **Polling cada 30s**: red de seguridad si el socket se desconecta
   (redes restrictivas, app en segundo plano, reconexión en curso).

Esto garantiza que el saldo y las notificaciones nunca queden
desactualizados por mucho tiempo, incluso si el websocket falla.

## Producción

```bash
cp .env.prod .env
# Edita .env y reemplaza TODOS los valores "CAMBIAR_*"
./scripts/prod-up.sh
```

`docker-compose.override.yml` (bind mounts de código para hot-reload)
**solo se aplica quando se invoca `docker compose` sin `-f` explícito**;
`prod-up.sh` siempre apunta a `docker-compose.yml` directamente, por lo
que producción nunca monta el código fuente como volumen editable.

## Estructura del repositorio

```
apps/
  django-oauth/   ← Authorization Server OAuth2 (Django 5)
  laravel/        ← API de negocio (Laravel 8 / PHP 7.4)
  socket/         ← Servicio de tiempo real (Node + Socket.IO)
  react/          ← Frontend web SPA (usuario + admin)
  flutter/        ← App móvil (build local)
database/
  init/           ← Scripts de inicialización de PostgreSQL
proxy/            ← Configuración nginx (entrada única)
scripts/          ← Scripts de arranque, seed, logs, reset
logs/             ← Logs forenses montados desde los contenedores
```

## Implementación Catálogo Inteligente + Wallet + Sistema de puntos

Se agregó catálogo por categorías estratégicas, geolocalización, recompensas universitarias, wallet extendida y acciones de puntos por interacción con la app/ecosistema UPeU.

Aplicar sin perder data importada:

```bash
bash scripts/apply-intelligent-catalog-wallet-points.sh
```

Detalle técnico: `IMPLEMENTACION_CATALOGO_WALLET_PUNTOS.md`.
