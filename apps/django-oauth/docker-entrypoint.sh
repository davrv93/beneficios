#!/bin/sh
set -e

echo "[django-oauth] Esperando PostgreSQL en ${DB_HOST:-postgres}:${DB_PORT:-5432}..."
until python -c "
import socket, os, sys
s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
s.settimeout(2)
try:
    s.connect(('${DB_HOST:-postgres}', int('${DB_PORT:-5432}')))
    sys.exit(0)
except Exception:
    sys.exit(1)
"; do
  sleep 2
done
echo "[django-oauth] PostgreSQL disponible."

echo "[django-oauth] Aplicando migraciones..."
python manage.py migrate --noinput

echo "[django-oauth] Recolectando archivos estáticos..."
python manage.py collectstatic --noinput

if [ "${DJANGO_AUTO_SEED:-true}" = "true" ]; then
  echo "[django-oauth] Ejecutando seed de usuarios y aplicación OAuth..."
  python manage.py seed_upeu_users || echo "[django-oauth] Seed ya aplicado o falló de forma no crítica."
fi

echo "[django-oauth] Listo. Iniciando proceso: $@"
exec "$@"
