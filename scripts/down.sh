#!/bin/bash
# ============================================================
# UPeU Fidelidad — Detener el stack (conserva los volúmenes/datos)
# ============================================================
set -e
cd "$(dirname "$0")/.."

echo "→ Deteniendo contenedores (los datos en volúmenes se conservan)..."
docker compose down

echo "Listo. Para volver a levantar: ./scripts/dev-up.sh"
