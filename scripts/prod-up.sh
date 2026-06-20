#!/bin/bash
# ============================================================
# UPeU Fidelidad — Levantar entorno de PRODUCCIÓN
# ============================================================
set -e

cd "$(dirname "$0")/.."

echo "=============================================="
echo " UPeU Fidelidad — Levantando entorno PROD"
echo "=============================================="

if [ ! -f .env ]; then
  echo "ERROR: No existe .env. Copia .env.prod a .env y REEMPLAZA"
  echo "todos los valores 'CAMBIAR_*' antes de continuar."
  exit 1
fi

if grep -q "CAMBIAR_" .env; then
  echo "ERROR: El archivo .env todavía contiene valores placeholder"
  echo "(CAMBIAR_PASSWORD_SEGURO, etc). Reemplázalos antes de desplegar a producción."
  exit 1
fi

echo "→ Construyendo imágenes de producción..."
docker compose -f docker-compose.yml build

echo "→ Levantando contenedores..."
docker compose -f docker-compose.yml up -d

echo "→ Esperando a que PostgreSQL esté saludable..."
until [ "$(docker inspect -f '{{.State.Health.Status}}' fidelidad_postgres_prod 2>/dev/null)" = "healthy" ]; do
  sleep 2
  echo "   ...esperando postgres"
done

echo "→ Ejecutando migraciones de Laravel (sin seed en prod)..."
docker compose exec -T laravel php artisan migrate --force

echo "→ Optimizando Laravel para producción..."
docker compose exec -T laravel php artisan config:cache
docker compose exec -T laravel php artisan route:cache
docker compose exec -T laravel php artisan event:cache

echo ""
echo "=============================================="
echo " Stack de PRODUCCIÓN levantado."
echo " Verifica los logs con: docker compose logs -f"
echo "=============================================="
