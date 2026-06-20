#!/bin/bash
# ============================================================
# Se ejecuta automáticamente la PRIMERA vez que el volumen de
# Postgres se crea (docker-entrypoint-initdb.d). La imagen oficial
# de postgres solo crea la base definida en POSTGRES_DB; este script
# crea además la base separada que usa Django OAuth
# (upeu_fidelidad_oauth), dentro de la MISMA instancia de Postgres,
# para no levantar un segundo contenedor de base de datos.
# ============================================================
set -e

OAUTH_DB="${OAUTH_DB_NAME:-upeu_fidelidad_oauth}"

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    SELECT 'CREATE DATABASE "${OAUTH_DB}"'
    WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = '${OAUTH_DB}')\gexec
    GRANT ALL PRIVILEGES ON DATABASE "${OAUTH_DB}" TO "$POSTGRES_USER";
EOSQL

echo "Base de datos '${OAUTH_DB}' verificada/creada correctamente."
