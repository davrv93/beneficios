ARG NODE_VERSION=20
FROM node:${NODE_VERSION}-alpine AS build

ARG VITE_MODE=production
ARG VITE_API_URL=/api
ARG VITE_SOCKET_URL=/socket.io
ARG VITE_OAUTH_URL=/oauth

ENV VITE_API_URL=${VITE_API_URL} \
    VITE_SOCKET_URL=${VITE_SOCKET_URL} \
    VITE_OAUTH_URL=${VITE_OAUTH_URL}

WORKDIR /app
COPY package*.json ./
RUN npm install

COPY . .
RUN npm run build

# ── Etapa final: nginx sirviendo el build estático ──────────────────
FROM nginx:1.27-alpine

COPY --from=build /app/dist /usr/share/nginx/html
COPY nginx.app.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

HEALTHCHECK --interval=15s --timeout=5s --retries=10 \
  CMD wget -q -O /dev/null http://127.0.0.1:80/ || exit 1
