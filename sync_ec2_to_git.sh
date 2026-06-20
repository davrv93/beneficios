#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="/home/ubuntu/upeu-fidelidad"
GIT_URL="https://github.com/davrv93/beneficios.git"
DEFAULT_BRANCH="main"

cd "$PROJECT_DIR"

echo "========================================================"
echo " Sincronizar cambios EC2/containers hacia GitHub"
echo " Proyecto: $PROJECT_DIR"
echo " Repo:     $GIT_URL"
echo "========================================================"

STAMP="$(date +%Y%m%d_%H%M%S)"
SYNC_DIR="deploy/container-sync-${STAMP}"
mkdir -p "$SYNC_DIR"

echo ""
echo "== 1/9 Detectando contenedores =="
PROXY_CONTAINER="$(sudo docker ps --format '{{.Names}}' | grep -E '^fidelidad_proxy_dev$|proxy' | head -1 || true)"
LARAVEL_CONTAINER="$(sudo docker ps --format '{{.Names}}' | grep -E '^fidelidad_laravel_dev$|laravel' | grep -v worker | grep -v scheduler | grep -v import | head -1 || true)"
REACT_CONTAINER="$(sudo docker ps --format '{{.Names}}' | grep -E '^fidelidad_react_dev$|react' | head -1 || true)"

echo "Proxy:   ${PROXY_CONTAINER:-NO_DETECTADO}"
echo "Laravel: ${LARAVEL_CONTAINER:-NO_DETECTADO}"
echo "React:   ${REACT_CONTAINER:-NO_DETECTADO}"

echo ""
echo "== 2/9 Copiando configuraciones reales desde containers =="

if [ -n "${PROXY_CONTAINER:-}" ]; then
  mkdir -p deploy/nginx-hotfix
  sudo docker cp "$PROXY_CONTAINER":/etc/nginx/conf.d/default.conf deploy/nginx-hotfix/proxy_default.conf 2>/dev/null || true
  sudo chown -R ubuntu:ubuntu deploy/nginx-hotfix 2>/dev/null || true
fi

if [ -n "${LARAVEL_CONTAINER:-}" ]; then
  mkdir -p deploy/laravel-nginx-current

  sudo docker exec "$LARAVEL_CONTAINER" sh -lc '
    find /etc/nginx -type f \( -name "*.conf" -o -name "nginx.conf" \) 2>/dev/null | sort
  ' > "$SYNC_DIR/laravel_nginx_files.txt" || true

  while IFS= read -r f; do
    [ -z "$f" ] && continue
    safe_name="$(echo "$f" | sed "s#^/##; s#/#__#g")"
    sudo docker cp "$LARAVEL_CONTAINER":"$f" "deploy/laravel-nginx-current/${safe_name}" 2>/dev/null || true
  done < "$SYNC_DIR/laravel_nginx_files.txt"

  sudo chown -R ubuntu:ubuntu deploy/laravel-nginx-current 2>/dev/null || true
fi

echo ""
echo "== 3/9 Asegurando archivos persistentes de upload grande =="

mkdir -p apps/laravel/docker/php/conf.d
cat > apps/laravel/docker/php/conf.d/99-upload-large.ini <<'INI'
upload_max_filesize=800M
post_max_size=800M
memory_limit=1024M
max_execution_time=1800
max_input_time=1800
max_file_uploads=20
INI

if [ ! -f docker-compose.413.override.yml ]; then
  cat > docker-compose.413.override.yml <<'YAML'
services:
  proxy:
    volumes:
      - ./deploy/nginx-hotfix/proxy_default.conf:/etc/nginx/conf.d/default.conf:ro

  laravel:
    volumes:
      - ./apps/laravel/docker/php/conf.d/99-upload-large.ini:/usr/local/etc/php/conf.d/99-upload-large.ini:ro
      - ./logs/laravel:/var/www/laravel/storage/logs
      - ./apps/laravel/storage/app:/var/www/laravel/storage/app

  laravel-worker:
    volumes:
      - ./apps/laravel/docker/php/conf.d/99-upload-large.ini:/usr/local/etc/php/conf.d/99-upload-large.ini:ro
      - ./logs/laravel:/var/www/laravel/storage/logs
      - ./apps/laravel/storage/app:/var/www/laravel/storage/app

  laravel-scheduler:
    volumes:
      - ./apps/laravel/docker/php/conf.d/99-upload-large.ini:/usr/local/etc/php/conf.d/99-upload-large.ini:ro
      - ./logs/laravel:/var/www/laravel/storage/logs
      - ./apps/laravel/storage/app:/var/www/laravel/storage/app

  laravel-import-worker:
    volumes:
      - ./apps/laravel/docker/php/conf.d/99-upload-large.ini:/usr/local/etc/php/conf.d/99-upload-large.ini:ro
      - ./logs/laravel:/var/www/laravel/storage/logs
      - ./apps/laravel/storage/app:/var/www/laravel/storage/app
YAML
fi

echo ""
echo "== 4/9 Protegiendo archivos sensibles/no versionables =="

touch .gitignore

cat >> .gitignore <<'GITIGNORE'

# EC2/local sensitive files
.env
.env.*
*.pem
*.key
*.crt

# Runtime/generated
backups/
logs/
storage/logs/
apps/laravel/storage/logs/
apps/laravel/storage/framework/cache/
apps/laravel/storage/framework/sessions/
apps/laravel/storage/framework/views/
apps/laravel/storage/app/imports/
apps/laravel/storage/app/*.csv
apps/laravel/storage/app/**/*.csv

# Big local imports
*.csv
*.xlsx
*.xls

# Node/PHP generated
node_modules/
vendor/
dist/
build/
GITIGNORE

# Quitar del index si por error estaban staged/tracked en esta operación.
git rm --cached --ignore-unmatch .env apps/laravel/.env apps/react/.env docker-compose.override.yml 2>/dev/null || true

echo ""
echo "== 5/9 Inicializando/verificando Git =="

if [ ! -d .git ]; then
  git init
fi

if git remote get-url origin >/dev/null 2>&1; then
  git remote set-url origin "$GIT_URL"
else
  git remote add origin "$GIT_URL"
fi

CURRENT_BRANCH="$(git branch --show-current || true)"
if [ -z "$CURRENT_BRANCH" ]; then
  CURRENT_BRANCH="$DEFAULT_BRANCH"
  git checkout -B "$CURRENT_BRANCH"
fi

echo "Branch local: $CURRENT_BRANCH"

echo ""
echo "== 6/9 Preparando cambios para commit =="

# Agregamos el código y configuración, evitando datos runtime.
git add .gitignore || true

[ -d apps/laravel/app ] && git add apps/laravel/app || true
[ -d apps/laravel/routes ] && git add apps/laravel/routes || true
[ -d apps/laravel/database ] && git add apps/laravel/database || true
[ -d apps/laravel/docker ] && git add apps/laravel/docker || true

[ -d apps/react/src ] && git add apps/react/src || true
[ -d apps/react/public ] && git add apps/react/public || true
[ -f apps/react/package.json ] && git add apps/react/package.json || true
[ -f apps/react/package-lock.json ] && git add apps/react/package-lock.json || true
[ -f apps/react/vite.config.ts ] && git add apps/react/vite.config.ts || true
[ -f apps/react/vite.config.js ] && git add apps/react/vite.config.js || true

[ -f docker-compose.yml ] && git add docker-compose.yml || true
[ -f docker-compose.ec2.override.yml ] && git add docker-compose.ec2.override.yml || true
[ -f docker-compose.import-worker.override.yml ] && git add docker-compose.import-worker.override.yml || true
[ -f docker-compose.413.override.yml ] && git add docker-compose.413.override.yml || true

[ -d deploy/nginx-hotfix ] && git add deploy/nginx-hotfix || true
[ -d deploy/laravel-nginx-current ] && git add deploy/laravel-nginx-current || true

# Nunca subir datos de importación, logs, backups ni credenciales.
git reset -- backups logs 2>/dev/null || true
git reset -- apps/laravel/storage 2>/dev/null || true
git reset -- "*.csv" "*.xlsx" "*.xls" "*.pem" "*.key" "*.crt" 2>/dev/null || true
git reset -- .env apps/laravel/.env apps/react/.env 2>/dev/null || true

echo ""
echo "== 7/9 Validación de archivos grandes staged =="

LARGE_FILES="$(git diff --cached --name-only | while read -r f; do
  [ -f "$f" ] || continue
  size="$(wc -c < "$f" | tr -d ' ')"
  if [ "$size" -gt 50000000 ]; then
    echo "$f ($size bytes)"
  fi
done)"

if [ -n "$LARGE_FILES" ]; then
  echo "ERROR: hay archivos mayores a 50MB staged. No se hará commit:"
  echo "$LARGE_FILES"
  echo "Desmárcalos con: git reset -- <archivo>"
  exit 1
fi

echo ""
echo "== Archivos staged =="
git diff --cached --name-status || true

if git diff --cached --quiet; then
  echo ""
  echo "No hay cambios staged para commitear."
  exit 0
fi

echo ""
read -r -p "¿Confirmas commit y push a GitHub? Escribe SI para continuar: " CONFIRM
if [ "$CONFIRM" != "SI" ]; then
  echo "Cancelado."
  exit 0
fi

echo ""
echo "== 8/9 Commit =="

git config user.name "EC2 Deploy Bot"
git config user.email "deploy@upeu.local"

COMMIT_MSG="sync: cambios EC2 importacion CSV y configuracion nginx $(date +%Y-%m-%d_%H-%M-%S)"
git commit -m "$COMMIT_MSG"

echo ""
echo "== 9/9 Push seguro a GitHub =="

echo "Pega tu NUEVO token GitHub. No se mostrará en pantalla."
read -r -s -p "GitHub token: " GITHUB_TOKEN
echo ""

ASKPASS_FILE="/tmp/git-askpass-${USER}-$$.sh"
cat > "$ASKPASS_FILE" <<'ASKPASS'
#!/usr/bin/env sh
case "$1" in
  *Username*) echo "x-access-token" ;;
  *Password*) printf "%s" "$GITHUB_TOKEN" ;;
  *) echo "" ;;
esac
ASKPASS

chmod 700 "$ASKPASS_FILE"

export GITHUB_TOKEN
export GIT_ASKPASS="$ASKPASS_FILE"
export GIT_TERMINAL_PROMPT=0

git push origin "HEAD:${CURRENT_BRANCH}"

rm -f "$ASKPASS_FILE"
unset GITHUB_TOKEN
unset GIT_ASKPASS
unset GIT_TERMINAL_PROMPT

echo ""
echo "========================================================"
echo " Push completado."
echo " Branch: $CURRENT_BRANCH"
echo " Repo:   $GIT_URL"
echo "========================================================"
