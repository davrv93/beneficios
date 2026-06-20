#!/usr/bin/env bash
set -euo pipefail

# ==========================================================
# DEPLOY UPeU Fidelidad a EC2
# ==========================================================

EC2_HOST="${EC2_HOST:-18.222.166.140}"
PEM="${PEM:-$HOME/Downloads/cur.pem}"
EC2_USER="${EC2_USER:-ubuntu}"

REMOTE_DIR="${REMOTE_DIR:-/home/${EC2_USER}/upeu-fidelidad}"

MAIN_WEB_PORT="${MAIN_WEB_PORT:-39080}"
FLUTTER_WEB_PORT="${FLUTTER_WEB_PORT:-39081}"

# Para Flutter Web usamos /api y Nginx interno lo proxya hacia el servicio proxy.
FLUTTER_WEB_API_BASE="${FLUTTER_WEB_API_BASE:-/api}"

SSH_OPTS=(
  -i "$PEM"
  -o StrictHostKeyChecking=accept-new
  -o ServerAliveInterval=30
  -o ServerAliveCountMax=120
)

echo "=========================================================="
echo " Deploy UPeU Fidelidad"
echo " EC2:        $EC2_HOST"
echo " Usuario:    $EC2_USER"
echo " PEM:        $PEM"
echo " Remote dir: $REMOTE_DIR"
echo " Web main:   http://$EC2_HOST:$MAIN_WEB_PORT"
echo " Flutter:    http://$EC2_HOST:$FLUTTER_WEB_PORT"
echo "=========================================================="

if [ ! -f "$PEM" ]; then
  echo "ERROR: No existe el PEM en: $PEM"
  exit 1
fi

chmod 400 "$PEM"

# Detectar raíz del proyecto
if [ -f "docker-compose.yml" ] && [ -d "apps/flutter" ]; then
  PROJECT_ROOT="$(pwd)"
elif [ -f "../../docker-compose.yml" ] && [ -d "../../apps/flutter" ]; then
  cd ../..
  PROJECT_ROOT="$(pwd)"
else
  echo "ERROR: ejecuta desde la raíz del proyecto upeu-fidelidad."
  echo "Debe existir docker-compose.yml y apps/flutter."
  exit 1
fi

echo "Proyecto local: $PROJECT_ROOT"

echo ""
echo "== 1. Probando conexión SSH =="
ssh "${SSH_OPTS[@]}" "$EC2_USER@$EC2_HOST" "echo 'SSH OK en $(hostname)'" || {
  echo ""
  echo "No conectó con usuario ubuntu. Probando ec2-user..."
  EC2_USER="ec2-user"
  REMOTE_DIR="/home/${EC2_USER}/upeu-fidelidad"
  ssh "${SSH_OPTS[@]}" "$EC2_USER@$EC2_HOST" "echo 'SSH OK en $(hostname)'"
}

echo ""
echo "Usuario final EC2: $EC2_USER"
echo "Remote dir final:  $REMOTE_DIR"

echo ""
echo "== 2. Construyendo Flutter Web local =="
if ! command -v flutter >/dev/null 2>&1; then
  echo "ERROR: Flutter no está disponible en tu Mac."
  echo "Instala/configura Flutter o ejecuta export PATH=..."
  exit 1
fi

rm -rf deploy/flutter-web
mkdir -p deploy/flutter-web

pushd apps/flutter >/dev/null
flutter pub get
flutter build web --release \
  --dart-define=API_BASE_URL="$FLUTTER_WEB_API_BASE"
popd >/dev/null

cp -R apps/flutter/build/web/. deploy/flutter-web/

echo ""
echo "== 3. Creando Nginx para Flutter Web =="
cat > deploy/flutter-web-nginx.conf <<'NGINX'
server {
    listen 80;
    server_name _;

    root /usr/share/nginx/html;
    index index.html;

    client_max_body_size 100M;

    location / {
        try_files $uri $uri/ /index.html;
    }

    # Flutter Web usa API_BASE_URL=/api
    # Este proxy interno apunta al servicio "proxy" del docker-compose principal.
    location /api/ {
        proxy_pass http://proxy/api/;
        proxy_http_version 1.1;

        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location /socket.io/ {
        proxy_pass http://proxy/socket.io/;
        proxy_http_version 1.1;

        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|woff|woff2|ttf|map)$ {
        expires 7d;
        add_header Cache-Control "public, max-age=604800";
        try_files $uri =404;
    }
}
NGINX

echo ""
echo "== 4. Creando docker-compose override para Flutter Web =="
cat > docker-compose.ec2.override.yml <<YAML
services:
  flutter-web:
    image: nginx:alpine
    container_name: upeu_fidelidad_flutter_web
    restart: unless-stopped
    ports:
      - "${FLUTTER_WEB_PORT}:80"
    volumes:
      - ./deploy/flutter-web:/usr/share/nginx/html:ro
      - ./deploy/flutter-web-nginx.conf:/etc/nginx/conf.d/default.conf:ro
    depends_on:
      - proxy
YAML

echo ""
echo "== 5. Instalando Docker en EC2 si falta =="
ssh "${SSH_OPTS[@]}" "$EC2_USER@$EC2_HOST" 'bash -s' <<'REMOTE_INSTALL'
set -euo pipefail

echo "Sistema remoto:"
uname -a

if command -v docker >/dev/null 2>&1; then
  echo "Docker ya está instalado:"
  docker --version || true
else
  echo "Docker no existe. Instalando..."

  if command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update
    sudo apt-get install -y ca-certificates curl gnupg lsb-release git tar gzip

    # Instalación simple y estable desde repos Ubuntu
    sudo apt-get install -y docker.io docker-compose-plugin

  elif command -v yum >/dev/null 2>&1; then
    sudo yum install -y docker git tar gzip curl
    sudo systemctl enable --now docker

    # Instalar Docker Compose v2 como plugin si no existe
    if ! docker compose version >/dev/null 2>&1; then
      ARCH="$(uname -m)"
      case "$ARCH" in
        x86_64) COMPOSE_ARCH="x86_64" ;;
        aarch64|arm64) COMPOSE_ARCH="aarch64" ;;
        *) COMPOSE_ARCH="x86_64" ;;
      esac

      sudo mkdir -p /usr/local/lib/docker/cli-plugins
      sudo curl -SL "https://github.com/docker/compose/releases/download/v2.29.7/docker-compose-linux-${COMPOSE_ARCH}" \
        -o /usr/local/lib/docker/cli-plugins/docker-compose
      sudo chmod +x /usr/local/lib/docker/cli-plugins/docker-compose
    fi
  else
    echo "ERROR: no encuentro apt-get ni yum. Instala Docker manualmente."
    exit 1
  fi
fi

sudo systemctl enable --now docker || true
sudo usermod -aG docker "$USER" || true

echo "Docker final:"
sudo docker --version
sudo docker compose version
REMOTE_INSTALL

echo ""
echo "== 6. Subiendo proyecto a EC2 =="
ssh "${SSH_OPTS[@]}" "$EC2_USER@$EC2_HOST" "mkdir -p '$REMOTE_DIR'"

tar \
  --exclude='.git' \
  --exclude='node_modules' \
  --exclude='vendor' \
  --exclude='apps/react/node_modules' \
  --exclude='apps/flutter/.dart_tool' \
  --exclude='apps/flutter/build' \
  --exclude='apps/flutter/ios/Pods' \
  --exclude='apps/flutter/ios/Podfile.lock' \
  --exclude='apps/flutter/.flutter-plugins' \
  --exclude='apps/flutter/.flutter-plugins-dependencies' \
  --exclude='backups' \
  --exclude='storage/logs/*.log' \
  --exclude='*.log' \
  -czf - . | ssh "${SSH_OPTS[@]}" "$EC2_USER@$EC2_HOST" "tar -xzf - -C '$REMOTE_DIR'"

echo ""
echo "== 7. Levantando contenedores en EC2 =="
ssh "${SSH_OPTS[@]}" "$EC2_USER@$EC2_HOST" "bash -s" <<REMOTE_DEPLOY
set -euo pipefail

cd "$REMOTE_DIR"

echo "Directorio remoto:"
pwd
ls -la

echo ""
echo "Docker compose config:"
sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml config >/tmp/upeu_compose_config.txt
echo "OK compose config"

echo ""
echo "Levantando servicios..."
sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml up -d --build

echo ""
echo "Esperando servicios..."
sleep 12

echo ""
echo "Estado:"
sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml ps

echo ""
echo "Laravel optimize/migrate si existe contenedor laravel..."
sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml exec -T laravel php artisan optimize:clear || true
sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml exec -T laravel php artisan migrate --force || true

echo ""
echo "Reiniciando servicios web..."
sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml restart laravel proxy flutter-web || true

echo ""
echo "Últimos logs proxy:"
sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml logs --tail=60 proxy || true

echo ""
echo "Últimos logs flutter-web:"
sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml logs --tail=60 flutter-web || true

echo ""
echo "Health local main:"
curl -I --max-time 10 http://localhost:${MAIN_WEB_PORT} || true

echo ""
echo "Health local flutter-web:"
curl -I --max-time 10 http://localhost:${FLUTTER_WEB_PORT} || true
REMOTE_DEPLOY

echo ""
echo "=========================================================="
echo "DEPLOY TERMINADO"
echo ""
echo "Web principal / React / Proxy:"
echo "  http://$EC2_HOST:$MAIN_WEB_PORT"
echo ""
echo "Flutter Web:"
echo "  http://$EC2_HOST:$FLUTTER_WEB_PORT"
echo ""
echo "Para móvil Flutter físico/simulador usa:"
echo "  --dart-define=API_BASE_URL=http://$EC2_HOST:$MAIN_WEB_PORT"
echo ""
echo "Comandos útiles:"
echo "  ssh -i \"$PEM\" $EC2_USER@$EC2_HOST"
echo "  cd $REMOTE_DIR"
echo "  sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml ps"
echo "  sudo docker compose -f docker-compose.yml -f docker-compose.ec2.override.yml logs -f laravel proxy flutter-web"
echo "=========================================================="
