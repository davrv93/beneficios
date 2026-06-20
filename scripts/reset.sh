#!/bin/bash
# ============================================================
# UPeU Fidelidad — Reset completo (BORRA todos los datos)
# Útil para volver a un estado limpio durante desarrollo.
# ============================================================
set -e
cd "$(dirname "$0")/.."

read -p "Esto borrará TODOS los datos (Postgres, Redis). ¿Continuar? [y/N] " confirmacion
if [ "$confirmacion" != "y" ] && [ "$confirmacion" != "Y" ]; then
  echo "Cancelado."
  exit 0
fi

echo "→ Deteniendo y eliminando contenedores + volúmenes..."
docker compose down -v

echo "→ Reconstruyendo y levantando desde cero..."
./scripts/dev-up.sh

echo "→ Cargando datos de demo..."
./scripts/seed.sh

echo "Reset completo. Stack limpio y con datos de demo cargados."
