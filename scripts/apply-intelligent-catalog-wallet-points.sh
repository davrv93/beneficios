#!/usr/bin/env bash
set -euo pipefail

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="backups/${STAMP}_catalog_wallet_points"
mkdir -p "$BACKUP_DIR"

echo "== 1. Levantando servicios base =="
docker compose up -d postgres redis django-oauth socket

echo "== 2. Backup PostgreSQL completo antes de migrar =="
docker compose exec -T postgres sh -lc 'pg_dump -U "${POSTGRES_USER:-fidelidad_user}" -d "${POSTGRES_DB:-upeu_fidelidad}" -Fc' > "${BACKUP_DIR}/postgres_full.dump"

echo "== 3. Backup de datos importados/identidad =="
docker compose exec -T postgres sh -lc '
pg_dump -U "${POSTGRES_USER:-fidelidad_user}" -d "${POSTGRES_DB:-upeu_fidelidad}" \
  --data-only --column-inserts \
  -t public.identity_import_batches \
  -t public.erp_personas \
  -t public.oauth_import_users \
  -t public.persona_oauth_alignments \
  -t public.usuarios_fidelidad
' > "${BACKUP_DIR}/identity_imported_data.sql" || true

echo "== 4. Conteos antes =="
docker compose exec -T postgres sh -lc 'psql -U "${POSTGRES_USER:-fidelidad_user}" -d "${POSTGRES_DB:-upeu_fidelidad}" -Atc "
SELECT '\''erp_personas='\'' || CASE WHEN to_regclass('\''public.erp_personas'\'') IS NULL THEN 0 ELSE (SELECT COUNT(*) FROM public.erp_personas) END;
SELECT '\''oauth_import_users='\'' || CASE WHEN to_regclass('\''public.oauth_import_users'\'') IS NULL THEN 0 ELSE (SELECT COUNT(*) FROM public.oauth_import_users) END;
SELECT '\''usuarios_fidelidad='\'' || CASE WHEN to_regclass('\''public.usuarios_fidelidad'\'') IS NULL THEN 0 ELSE (SELECT COUNT(*) FROM public.usuarios_fidelidad) END;
"' | tee "${BACKUP_DIR}/counts_before.txt"

echo "== 5. Construyendo Laravel/React sin borrar volúmenes =="
docker compose up -d --build laravel react proxy

echo "== 6. Migraciones no destructivas y seeders funcionales =="
docker compose exec -T laravel php artisan migrate --force
docker compose exec -T laravel php artisan db:seed --class=AccionPuntosSeeder --force
docker compose exec -T laravel php artisan db:seed --class=RecompensaUniversidadSeeder --force
docker compose exec -T laravel php artisan optimize:clear

echo "== 7. Reiniciando workers =="
docker compose up -d laravel-worker laravel-scheduler

echo "== 8. Conteos después =="
docker compose exec -T postgres sh -lc 'psql -U "${POSTGRES_USER:-fidelidad_user}" -d "${POSTGRES_DB:-upeu_fidelidad}" -Atc "
SELECT '\''acciones_puntos='\'' || CASE WHEN to_regclass('\''public.acciones_puntos'\'') IS NULL THEN 0 ELSE (SELECT COUNT(*) FROM public.acciones_puntos) END;
SELECT '\''eventos_puntos='\'' || CASE WHEN to_regclass('\''public.eventos_puntos'\'') IS NULL THEN 0 ELSE (SELECT COUNT(*) FROM public.eventos_puntos) END;
SELECT '\''beneficios='\'' || CASE WHEN to_regclass('\''public.beneficios'\'') IS NULL THEN 0 ELSE (SELECT COUNT(*) FROM public.beneficios) END;
SELECT '\''recompensas_upeu='\'' || CASE WHEN to_regclass('\''public.beneficios'\'') IS NULL THEN 0 ELSE (SELECT COUNT(*) FROM public.beneficios WHERE es_recompensa_universidad = true) END;
"' | tee "${BACKUP_DIR}/counts_after.txt"

echo "== 9. Health =="
curl -i http://localhost:${PROXY_PORT:-39080}/healthz || true
curl -i http://localhost:${PROXY_PORT:-39080}/api/health || true

echo "LISTO. Backup: ${BACKUP_DIR}"
echo "No uses docker compose down -v si deseas conservar PostgreSQL."
