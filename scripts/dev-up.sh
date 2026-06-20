#!/bin/bash
# ============================================================
# UPeU Fidelidad — Levantar entorno de DESARROLLO
# ============================================================
set -e

cd "$(dirname "$0")/.."

echo "=============================================="
echo " UPeU Fidelidad — Levantando entorno DEV"
echo "=============================================="

if [ ! -f .env ]; then
  echo "→ Copiando .env.dev a .env..."
  cp .env.dev .env
else
  echo "→ .env ya existe, se mantiene tal cual."
fi

echo "→ Construyendo y levantando contenedores..."
docker compose up -d --build

echo "→ Esperando a que PostgreSQL esté saludable..."
until [ "$(docker inspect -f '{{.State.Health.Status}}' fidelidad_postgres_dev 2>/dev/null)" = "healthy" ]; do
  sleep 2
  echo "   ...esperando postgres"
done

echo "→ Ejecutando migraciones de Laravel..."
docker compose exec -T laravel php artisan migrate --force

echo "→ Limpiando caché de configuración de Laravel..."
docker compose exec -T laravel php artisan config:clear
docker compose exec -T laravel php artisan cache:clear

echo ""
echo "=============================================="
echo " Stack levantado correctamente."
echo "=============================================="
echo " Proxy unificado:   http://localhost:39080"
echo " React (directo):   http://localhost:39871"
echo " Laravel (health):  http://localhost:39080/api/health"
echo " Django OAuth:       http://localhost:39800/admin/"
echo " Socket.IO (health): http://localhost:39600/health"
echo " PgAdmin:            http://localhost:39433"
echo "=============================================="
echo ""
echo "Tip: corre ./scripts/seed.sh para cargar datos de demo"
echo "     (usuarios UPeU, catálogo, niveles, misiones)."
