#!/bin/bash
# ============================================================
# UPeU Fidelidad — Ver logs en vivo
# Uso: ./scripts/logs.sh [servicio]
# Sin argumento: muestra logs de todos los servicios.
# Servicios: laravel, laravel-worker, laravel-scheduler, django-oauth,
#            socket, react, proxy, postgres, redis
# ============================================================
cd "$(dirname "$0")/.."

if [ -z "$1" ]; then
  docker compose logs -f --tail=100
else
  docker compose logs -f --tail=100 "$1"
fi
