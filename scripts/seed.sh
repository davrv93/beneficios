#!/bin/bash
# ============================================================
# UPeU Fidelidad — Cargar datos de demo (seeders)
# Ejecuta el seed de usuarios/OAuth en Django y el seed completo
# del dominio de fidelidad (catálogo, niveles, misiones, etc) en Laravel.
# ============================================================
set -e

cd "$(dirname "$0")/.."

echo "=============================================="
echo " UPeU Fidelidad — Cargando datos de demo"
echo "=============================================="

echo "→ [1/2] Seed de Django (usuarios UPeU + apps OAuth)..."
docker compose exec -T django-oauth python manage.py seed_upeu_users

echo "→ [2/2] Seed de Laravel (catálogo, niveles, misiones, segmentos, transacciones demo)..."
docker compose exec -T laravel php artisan db:seed --force

echo ""
echo "=============================================="
echo " Datos de demo cargados correctamente."
echo "=============================================="
echo ""
echo " Usuarios de prueba (clave para todos: Upeu2026!):"
echo "   jperez          (estudiante, nivel Oro)"
echo "   mgarcia         (estudiante)"
echo "   lrodriguez      (egresado)"
echo "   acondori        (colaborador)"
echo "   admin_fidelidad (colaborador, admin del panel)"
echo "=============================================="
