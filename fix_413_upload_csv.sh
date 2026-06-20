#!/usr/bin/env bash
set -euo pipefail

echo "== Fix 413 Request Entity Too Large para CSV =="

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="backups/fix_413_${STAMP}"
mkdir -p "$BACKUP_DIR"
mkdir -p deploy/nginx-hotfix apps/laravel/docker/php/conf.d

PROXY_CONTAINER="$(sudo docker ps --format '{{.Names}}' | grep -E 'proxy' | head -1 || true)"
LARAVEL_CONTAINER="$(sudo docker ps --format '{{.Names}}' | grep -E 'laravel.*dev$|laravel' | grep -v worker | grep -v scheduler | head -1 || true)"

echo "Proxy container: ${PROXY_CONTAINER:-NO_DETECTADO}"
echo "Laravel container: ${LARAVEL_CONTAINER:-NO_DETECTADO}"

if [ -z "$PROXY_CONTAINER" ]; then
  echo "ERROR: no detecté contenedor proxy."
  sudo docker ps
  exit 1
fi

echo "== 1. Copiando nginx proxy actual =="
sudo docker cp "$PROXY_CONTAINER":/etc/nginx/conf.d/default.conf "$BACKUP_DIR/proxy_default.conf.bak"
cp "$BACKUP_DIR/proxy_default.conf.bak" deploy/nginx-hotfix/proxy_default.conf

echo "== 2. Inyectando client_max_body_size en proxy =="
python3 - <<'PY'
from pathlib import Path
p = Path("deploy/nginx-hotfix/proxy_default.conf")
txt = p.read_text()

if "client_max_body_size" not in txt:
    txt = txt.replace("{", "{\n    client_max_body_size 800M;\n    client_body_timeout 300s;\n    proxy_read_timeout 300s;\n    proxy_send_timeout 300s;", 1)
else:
    import re
    txt = re.sub(r"client_max_body_size\s+\S+;", "client_max_body_size 800M;", txt)

p.write_text(txt)
print("OK proxy_default.conf actualizado")
PY

echo "== 3. Crear php ini para uploads grandes =="
cat > apps/laravel/docker/php/conf.d/99-upload-large.ini <<'INI'
upload_max_filesize=800M
post_max_size=800M
memory_limit=1024M
max_execution_time=1800
max_input_time=1800
max_file_uploads=20
INI

echo "== 4. Crear override persistente =="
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
YAML

echo "== 5. Reiniciando proxy y Laravel con override =="
sudo docker compose \
  -f docker-compose.yml \
  -f docker-compose.ec2.override.yml \
  -f docker-compose.import-worker.override.yml \
  -f docker-compose.413.override.yml \
  up -d --force-recreate proxy laravel laravel-worker laravel-scheduler laravel-import-worker || true

echo "== 6. Validar Nginx proxy =="
sudo docker compose \
  -f docker-compose.yml \
  -f docker-compose.ec2.override.yml \
  -f docker-compose.import-worker.override.yml \
  -f docker-compose.413.override.yml \
  exec -T proxy nginx -T 2>/dev/null | grep -n "client_max_body_size" || true

echo "== 7. Validar PHP upload limits =="
sudo docker compose \
  -f docker-compose.yml \
  -f docker-compose.ec2.override.yml \
  -f docker-compose.import-worker.override.yml \
  -f docker-compose.413.override.yml \
  exec -T laravel php -i | grep -E "upload_max_filesize|post_max_size|memory_limit|max_execution_time|max_input_time" || true

echo "== 8. Health =="
curl -i http://localhost:39080/api/health || true

echo "LISTO. Vuelve a intentar subir el CSV."
