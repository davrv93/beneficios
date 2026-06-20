#!/usr/bin/env bash
set -euo pipefail

echo "== Fix tablas faltantes: import CSV + jobs + detección OAuth =="

COMPOSE_FILES="-f docker-compose.yml"
[ -f docker-compose.ec2.override.yml ] && COMPOSE_FILES="$COMPOSE_FILES -f docker-compose.ec2.override.yml"
[ -f docker-compose.import-worker.override.yml ] && COMPOSE_FILES="$COMPOSE_FILES -f docker-compose.import-worker.override.yml"

POSTGRES_SERVICE="$(sudo docker compose ps --services | grep -E '^(postgres|db|database)$' | head -1)"
if [ -z "$POSTGRES_SERVICE" ]; then
  echo "ERROR: no encuentro servicio postgres/db/database"
  sudo docker compose ps
  exit 1
fi

echo "Postgres service: $POSTGRES_SERVICE"

sudo docker compose exec -T "$POSTGRES_SERVICE" bash -lc '
DB="${POSTGRES_DB:-upeu_fidelidad}"
USER="${POSTGRES_USER:-fidelidad_user}"

psql -U "$USER" -d "$DB" <<SQL
CREATE TABLE IF NOT EXISTS identity_import_batches (
    id BIGSERIAL PRIMARY KEY,
    tipo VARCHAR(40) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT '\''PENDING'\'',
    original_filename VARCHAR(500),
    stored_filename VARCHAR(500),
    disk_path VARCHAR(500),
    total_rows BIGINT NOT NULL DEFAULT 0,
    processed_rows BIGINT NOT NULL DEFAULT 0,
    inserted_rows BIGINT NOT NULL DEFAULT 0,
    updated_rows BIGINT NOT NULL DEFAULT 0,
    skipped_rows BIGINT NOT NULL DEFAULT 0,
    error_rows BIGINT NOT NULL DEFAULT 0,
    error_message TEXT,
    created_by_email VARCHAR(255),
    metadata JSONB,
    started_at TIMESTAMP NULL,
    finished_at TIMESTAMP NULL,
    created_at TIMESTAMP NULL DEFAULT NOW(),
    updated_at TIMESTAMP NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS identity_import_batch_errors (
    id BIGSERIAL PRIMARY KEY,
    batch_id BIGINT NOT NULL REFERENCES identity_import_batches(id) ON DELETE CASCADE,
    row_number BIGINT,
    error_message TEXT,
    raw_payload JSONB,
    created_at TIMESTAMP NULL DEFAULT NOW(),
    updated_at TIMESTAMP NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS erp_personas (
    id BIGSERIAL PRIMARY KEY,
    codigo_upeu VARCHAR(100),
    numero_documento VARCHAR(100),
    nombres VARCHAR(255),
    apellidos VARCHAR(255),
    email VARCHAR(255),
    tipo_persona VARCHAR(100),
    sede VARCHAR(255),
    programa_academico VARCHAR(500),
    raw_payload JSONB,
    created_at TIMESTAMP NULL DEFAULT NOW(),
    updated_at TIMESTAMP NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS oauth_import_users (
    id BIGSERIAL PRIMARY KEY,
    username VARCHAR(255),
    email VARCHAR(255),
    codigo_upeu VARCHAR(100),
    nombres VARCHAR(255),
    apellidos VARCHAR(255),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    raw_payload JSONB,
    created_at TIMESTAMP NULL DEFAULT NOW(),
    updated_at TIMESTAMP NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS jobs (
    id BIGSERIAL PRIMARY KEY,
    queue VARCHAR(255) NOT NULL,
    payload TEXT NOT NULL,
    attempts SMALLINT NOT NULL,
    reserved_at INTEGER NULL,
    available_at INTEGER NOT NULL,
    created_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS failed_jobs (
    id BIGSERIAL PRIMARY KEY,
    uuid VARCHAR(255) UNIQUE,
    connection TEXT NOT NULL,
    queue TEXT NOT NULL,
    payload TEXT NOT NULL,
    exception TEXT NOT NULL,
    failed_at TIMESTAMP NOT NULL DEFAULT NOW()
);

ALTER TABLE usuarios_fidelidad
    ADD COLUMN IF NOT EXISTS oauth_sub VARCHAR(255),
    ADD COLUMN IF NOT EXISTS codigo_upeu VARCHAR(100),
    ADD COLUMN IF NOT EXISTS username VARCHAR(255),
    ADD COLUMN IF NOT EXISTS email VARCHAR(255),
    ADD COLUMN IF NOT EXISTS nombres VARCHAR(255),
    ADD COLUMN IF NOT EXISTS apellidos VARCHAR(255),
    ADD COLUMN IF NOT EXISTS tipo_usuario VARCHAR(100),
    ADD COLUMN IF NOT EXISTS sede VARCHAR(255),
    ADD COLUMN IF NOT EXISTS programa_academico VARCHAR(500),
    ADD COLUMN IF NOT EXISTS rol VARCHAR(50),
    ADD COLUMN IF NOT EXISTS estado VARCHAR(50),
    ADD COLUMN IF NOT EXISTS es_admin_fidelidad BOOLEAN DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS origen_identidad VARCHAR(255),
    ADD COLUMN IF NOT EXISTS metadata JSONB;

CREATE INDEX IF NOT EXISTS idx_identity_import_batches_status ON identity_import_batches(status);
CREATE INDEX IF NOT EXISTS idx_identity_import_batches_tipo ON identity_import_batches(tipo);
CREATE INDEX IF NOT EXISTS idx_identity_import_batches_created ON identity_import_batches(created_at);
CREATE INDEX IF NOT EXISTS idx_identity_import_batch_errors_batch ON identity_import_batch_errors(batch_id);

CREATE INDEX IF NOT EXISTS idx_erp_personas_codigo ON erp_personas(codigo_upeu);
CREATE INDEX IF NOT EXISTS idx_erp_personas_doc ON erp_personas(numero_documento);
CREATE INDEX IF NOT EXISTS idx_erp_personas_email ON erp_personas(email);

CREATE INDEX IF NOT EXISTS idx_oauth_import_users_username ON oauth_import_users(username);
CREATE INDEX IF NOT EXISTS idx_oauth_import_users_email ON oauth_import_users(email);
CREATE INDEX IF NOT EXISTS idx_oauth_import_users_codigo ON oauth_import_users(codigo_upeu);

CREATE INDEX IF NOT EXISTS idx_jobs_queue ON jobs(queue);
CREATE INDEX IF NOT EXISTS idx_usuarios_fidelidad_oauth_sub ON usuarios_fidelidad(oauth_sub);
CREATE INDEX IF NOT EXISTS idx_usuarios_fidelidad_codigo ON usuarios_fidelidad(codigo_upeu);
CREATE INDEX IF NOT EXISTS idx_usuarios_fidelidad_username ON usuarios_fidelidad(username);
CREATE INDEX IF NOT EXISTS idx_usuarios_fidelidad_email ON usuarios_fidelidad(email);
SQL

echo "== Tablas creadas/verificadas =="
psql -U "$USER" -d "$DB" -c "
SELECT table_name
FROM information_schema.tables
WHERE table_schema = '\''public'\''
  AND table_name IN (
    '\''identity_import_batches'\'',
    '\''identity_import_batch_errors'\'',
    '\''erp_personas'\'',
    '\''oauth_import_users'\'',
    '\''jobs'\'',
    '\''failed_jobs'\'',
    '\''usuarios_fidelidad'\''
  )
ORDER BY table_name;
"

echo "== Candidatas de tabla OAuth/Django =="
psql -U "$USER" -d "$DB" -c "
SELECT c.table_name,
       string_agg(c.column_name, '\'','\'' ORDER BY c.column_name) AS columns
FROM information_schema.columns c
WHERE c.table_schema = '\''public'\''
  AND c.column_name IN ('\''id'\'','\''username'\'','\''password'\'','\''email'\'','\''first_name'\'','\''last_name'\'','\''is_active'\'','\''is_staff'\'','\''is_superuser'\'')
GROUP BY c.table_name
HAVING COUNT(*) >= 3
ORDER BY c.table_name;
"
'

echo "== Limpiar cache Laravel =="
sudo docker compose $COMPOSE_FILES exec -T laravel php artisan optimize:clear || true

echo "== Reiniciar Laravel / worker si existe =="
sudo docker compose $COMPOSE_FILES restart laravel proxy || true

if sudo docker compose $COMPOSE_FILES ps --services | grep -q '^laravel-import-worker$'; then
  sudo docker compose $COMPOSE_FILES up -d --force-recreate laravel-import-worker
fi

if sudo docker compose $COMPOSE_FILES ps --services | grep -q '^laravel-worker$'; then
  sudo docker compose $COMPOSE_FILES up -d --force-recreate laravel-worker
fi

echo "== Verificación final =="
sudo docker compose exec -T "$POSTGRES_SERVICE" bash -lc '
DB="${POSTGRES_DB:-upeu_fidelidad}"
USER="${POSTGRES_USER:-fidelidad_user}"

psql -U "$USER" -d "$DB" -c "
SELECT id, tipo, status, processed_rows, total_rows, inserted_rows, updated_rows, skipped_rows, error_rows
FROM identity_import_batches
ORDER BY id DESC
LIMIT 5;
"

psql -U "$USER" -d "$DB" -c "
SELECT id, queue, attempts, available_at, created_at
FROM jobs
ORDER BY id DESC
LIMIT 5;
"
'

echo "LISTO."
