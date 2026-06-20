#!/usr/bin/env bash
set -euo pipefail

# Instalador completo del modulo Importacion CSV UPeU Fidelidad
# Incluye: PostgreSQL, Laravel Controller/Job, React Admin y worker de cola.

PROJECT_DIR="${PROJECT_DIR:-/home/ubuntu/upeu-fidelidad}"
cd "$PROJECT_DIR"

STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="backups/importacion_csv_full_v2_${STAMP}"
mkdir -p "$BACKUP_DIR"

echo "========================================================"
echo " Instalando modulo Importacion CSV - UPeU Fidelidad"
echo " Proyecto: $PROJECT_DIR"
echo " Backup:   $BACKUP_DIR"
echo "========================================================"

# Compose base
COMPOSE_FILES="-f docker-compose.yml"
if [ -f docker-compose.ec2.override.yml ]; then
  COMPOSE_FILES="$COMPOSE_FILES -f docker-compose.ec2.override.yml"
fi

# Detectar servicios
POSTGRES_SERVICE="$(sudo docker compose ps --services | grep -E '^(postgres|db|database)$' | head -1 || true)"
if [ -z "$POSTGRES_SERVICE" ]; then
  echo "ERROR: no encuentro servicio postgres/db/database. Servicios actuales:"
  sudo docker compose ps --services
  exit 1
fi

echo "Postgres service: $POSTGRES_SERVICE"

LARAVEL_WORKDIR="/var/www/laravel"
if [ -f apps/laravel/Dockerfile ]; then
  DETECTED_WORKDIR="$(grep -E '^WORKDIR ' apps/laravel/Dockerfile | tail -1 | awk '{print $2}' || true)"
  if [ -n "${DETECTED_WORKDIR:-}" ]; then
    LARAVEL_WORKDIR="$DETECTED_WORKDIR"
  fi
fi
echo "Laravel workdir: $LARAVEL_WORKDIR"

echo "Laravel workdir: $LARAVEL_WORKDIR"

mkdir -p apps/laravel/app/Jobs
mkdir -p apps/laravel/app/Http/Controllers/Api/Admin
mkdir -p apps/react/src/pages/admin
mkdir -p apps/laravel/storage/app/imports/identity
mkdir -p logs/laravel

cp apps/laravel/routes/api.php "$BACKUP_DIR/api.php.bak" 2>/dev/null || true
cp apps/react/src/App.tsx "$BACKUP_DIR/App.tsx.bak" 2>/dev/null || true
cp apps/react/src/components/layout/LayoutAdmin.tsx "$BACKUP_DIR/LayoutAdmin.tsx.bak" 2>/dev/null || true
cp apps/react/src/pages/admin/IdentityImportAdmin.tsx "$BACKUP_DIR/IdentityImportAdmin.tsx.bak" 2>/dev/null || true
cp apps/laravel/app/Jobs/ProcessIdentityImportCsvJob.php "$BACKUP_DIR/ProcessIdentityImportCsvJob.php.bak" 2>/dev/null || true
cp apps/laravel/app/Http/Controllers/Api/Admin/IdentityImportController.php "$BACKUP_DIR/IdentityImportController.php.bak" 2>/dev/null || true

# 1) PostgreSQL: tablas del modulo
cat > "$BACKUP_DIR/create_identity_import_tables.sql" <<'SQL'
CREATE TABLE IF NOT EXISTS identity_import_batches (
    id BIGSERIAL PRIMARY KEY,
    tipo VARCHAR(40) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'PENDING',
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
    oauth_id VARCHAR(100),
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
CREATE INDEX IF NOT EXISTS idx_oauth_import_users_oauth_id ON oauth_import_users(oauth_id);
CREATE INDEX IF NOT EXISTS idx_oauth_import_users_username ON oauth_import_users(username);
CREATE INDEX IF NOT EXISTS idx_oauth_import_users_email ON oauth_import_users(email);
CREATE INDEX IF NOT EXISTS idx_oauth_import_users_codigo ON oauth_import_users(codigo_upeu);
CREATE INDEX IF NOT EXISTS idx_jobs_queue ON jobs(queue);
CREATE INDEX IF NOT EXISTS idx_usuarios_fidelidad_oauth_sub ON usuarios_fidelidad(oauth_sub);
CREATE INDEX IF NOT EXISTS idx_usuarios_fidelidad_codigo ON usuarios_fidelidad(codigo_upeu);
CREATE INDEX IF NOT EXISTS idx_usuarios_fidelidad_username ON usuarios_fidelidad(username);
CREATE INDEX IF NOT EXISTS idx_usuarios_fidelidad_email ON usuarios_fidelidad(email);
SQL

echo "== 1/8 Creando tablas en PostgreSQL =="
sudo docker compose exec -T "$POSTGRES_SERVICE" bash -lc '
DB="${POSTGRES_DB:-upeu_fidelidad}"
USER="${POSTGRES_USER:-fidelidad_user}"
psql -U "$USER" -d "$DB"' < "$BACKUP_DIR/create_identity_import_tables.sql"

# 2) Laravel Job
cat > apps/laravel/app/Jobs/ProcessIdentityImportCsvJob.php <<'PHP'
<?php

namespace App\Jobs;

use Exception;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;

class ProcessIdentityImportCsvJob implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public $tries = 3;
    public $timeout = 1800;

    protected $batchId;
    protected $oauthUserTable = null;
    protected $columnsCache = [];

    public function __construct($batchId)
    {
        $this->batchId = (int) $batchId;
    }

    public function handle(): void
    {
        $batch = DB::table('identity_import_batches')->where('id', $this->batchId)->first();
        if (!$batch) {
            return;
        }

        DB::table('identity_import_batches')->where('id', $this->batchId)->update([
            'status' => 'RUNNING',
            'started_at' => now(),
            'error_message' => null,
            'updated_at' => now(),
        ]);

        try {
            $path = Storage::disk('local')->path($batch->disk_path);
            if (!is_file($path)) {
                throw new Exception('Archivo CSV no encontrado: ' . $batch->disk_path);
            }

            $delimiter = $this->detectDelimiter($path);
            $totalRows = $this->countRows($path, $delimiter);
            DB::table('identity_import_batches')->where('id', $this->batchId)->update([
                'total_rows' => $totalRows,
                'updated_at' => now(),
            ]);

            $handle = fopen($path, 'r');
            if (!$handle) {
                throw new Exception('No se pudo abrir el CSV.');
            }

            $headers = fgetcsv($handle, 0, $delimiter);
            if (!$headers) {
                throw new Exception('CSV sin cabeceras.');
            }
            $headers = array_map([$this, 'normalizeHeader'], $headers);

            $processed = 0;
            $inserted = 0;
            $updated = 0;
            $skipped = 0;
            $errors = 0;
            $rowNumber = 1;

            while (($data = fgetcsv($handle, 0, $delimiter)) !== false) {
                $rowNumber++;
                if ($this->isEmptyRow($data)) {
                    continue;
                }

                $row = $this->combineRow($headers, $data);

                try {
                    $result = $this->processRow($batch->tipo, $row);
                    if ($result === 'inserted') {
                        $inserted++;
                    } elseif ($result === 'updated') {
                        $updated++;
                    } else {
                        $skipped++;
                    }
                } catch (Exception $e) {
                    $errors++;
                    DB::table('identity_import_batch_errors')->insert([
                        'batch_id' => $this->batchId,
                        'row_number' => $rowNumber,
                        'error_message' => $e->getMessage(),
                        'raw_payload' => json_encode($row, JSON_UNESCAPED_UNICODE),
                        'created_at' => now(),
                        'updated_at' => now(),
                    ]);
                }

                $processed++;
                if ($processed % 100 === 0) {
                    $this->updateProgress($processed, $inserted, $updated, $skipped, $errors);
                }
            }

            fclose($handle);

            DB::table('identity_import_batches')->where('id', $this->batchId)->update([
                'status' => 'COMPLETED',
                'processed_rows' => $processed,
                'inserted_rows' => $inserted,
                'updated_rows' => $updated,
                'skipped_rows' => $skipped,
                'error_rows' => $errors,
                'finished_at' => now(),
                'updated_at' => now(),
            ]);

            $this->syncSequences();
        } catch (Exception $e) {
            DB::table('identity_import_batches')->where('id', $this->batchId)->update([
                'status' => 'FAILED',
                'error_message' => $e->getMessage(),
                'finished_at' => now(),
                'updated_at' => now(),
            ]);
            throw $e;
        }
    }

    protected function processRow($tipo, array $row): string
    {
        if ($tipo === 'erp_personas') {
            return $this->processErpPersona($row);
        }
        if ($tipo === 'oauth_users') {
            return $this->processOAuthUser($row);
        }
        throw new Exception('Tipo de importacion no soportado: ' . $tipo);
    }

    protected function processErpPersona(array $row): string
    {
        $codigo = $this->pick($row, ['codigo_upeu', 'codigo', 'cod_upeu', 'id_persona', 'id_erp', 'id_acad']);
        $documento = $this->pick($row, ['numero_documento', 'num_documento', 'documento', 'dni', 'doc_number']);
        $email = $this->pick($row, ['correo_inst', 'correo_institucional', 'email', 'correo']);
        $nombres = $this->pick($row, ['nombres', 'nombre', 'first_name']);
        $paterno = $this->pick($row, ['paterno', 'apellido_paterno']);
        $materno = $this->pick($row, ['materno', 'apellido_materno']);
        $apellidos = trim(($paterno ?: '') . ' ' . ($materno ?: ''));
        if ($apellidos === '') {
            $apellidos = $this->pick($row, ['apellidos', 'apellido', 'last_name']);
        }
        $tipoPersona = $this->pick($row, ['tipo_persona', 'tipo_usuario', 'tipo'], 'alumno');
        $sede = $this->pick($row, ['sede', 'campus']);
        $programa = $this->pick($row, ['nombre_plan', 'programa_academico', 'programa', 'escuela', 'carrera']);

        if (!$codigo && !$documento && !$email) {
            return 'skipped';
        }

        $where = $codigo ? ['codigo_upeu' => $codigo] : ($documento ? ['numero_documento' => $documento] : ['email' => $email]);
        $exists = DB::table('erp_personas')->where($where)->exists();

        DB::table('erp_personas')->updateOrInsert($where, [
            'codigo_upeu' => $codigo,
            'numero_documento' => $documento,
            'nombres' => $nombres,
            'apellidos' => $apellidos,
            'email' => $email,
            'tipo_persona' => $tipoPersona,
            'sede' => $sede,
            'programa_academico' => $programa,
            'raw_payload' => json_encode($row, JSON_UNESCAPED_UNICODE),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $this->syncUsuarioFidelidad([
            'oauth_sub' => null,
            'codigo_upeu' => $codigo,
            'username' => $codigo ?: ($documento ?: $email),
            'email' => $email,
            'nombres' => $nombres,
            'apellidos' => $apellidos,
            'tipo_usuario' => $tipoPersona,
            'sede' => $sede,
            'programa_academico' => $programa,
            'rol' => 'USER',
            'estado' => 'ACTIVO',
            'es_admin_fidelidad' => false,
            'origen_identidad' => 'csv_erp_personas',
            'metadata' => json_encode(['documento' => $documento, 'batch_id' => $this->batchId], JSON_UNESCAPED_UNICODE),
        ]);

        return $exists ? 'updated' : 'inserted';
    }

    protected function processOAuthUser(array $row): string
    {
        $oauthId = $this->pick($row, ['id', 'oauth_id', 'user_id']);
        $username = $this->pick($row, ['username', 'usuario', 'user', 'login']);
        $email = $this->pick($row, ['email', 'correo', 'correo_institucional']);
        $doc = $this->pick($row, ['doc_number', 'numero_documento', 'num_documento', 'dni']);
        $codigo = $this->pick($row, ['codigo_upeu', 'codigo', 'cod_upeu']) ?: ($doc ?: $username);
        if (!$username) {
            $username = $codigo ?: $email;
        }
        if (!$username && !$email) {
            return 'skipped';
        }

        $firstName = $this->pick($row, ['first_name', 'nombres', 'nombre']);
        $lastName = $this->pick($row, ['last_name', 'apellidos', 'apellido']);
        $password = $this->pick($row, ['password'], '!');
        $where = $oauthId ? ['oauth_id' => (string) $oauthId] : ($username ? ['username' => $username] : ['email' => $email]);
        $exists = DB::table('oauth_import_users')->where($where)->exists();

        DB::table('oauth_import_users')->updateOrInsert($where, [
            'oauth_id' => $oauthId ? (string) $oauthId : null,
            'username' => $username,
            'email' => $email,
            'codigo_upeu' => $codigo,
            'nombres' => $firstName,
            'apellidos' => $lastName,
            'is_active' => $this->toBoolean($this->pick($row, ['is_active', 'active', 'activo'], true)),
            'raw_payload' => json_encode($row, JSON_UNESCAPED_UNICODE),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $oauthTable = $this->detectOAuthUserTable();
        $realOauthId = $oauthId;
        if ($oauthTable) {
            $realOauthId = $this->upsertOAuthTable($oauthTable, [
                'id' => $oauthId,
                'username' => $username,
                'password' => $password ?: '!',
                'email' => $email,
                'first_name' => $firstName,
                'last_name' => $lastName,
                'is_active' => $this->toBoolean($this->pick($row, ['is_active', 'active', 'activo'], true)),
                'is_staff' => $this->toBoolean($this->pick($row, ['is_staff'], false)),
                'is_superuser' => $this->toBoolean($this->pick($row, ['is_superuser'], false)),
                'date_joined' => $this->pick($row, ['date_joined', 'created_date'], now()),
                'last_login' => $this->pick($row, ['last_login']),
                'doc_number' => $doc,
                'doc_type' => $this->pick($row, ['doc_type']),
                'from_ldap' => $this->toBoolean($this->pick($row, ['from_ldap'], false)),
                'created_date' => $this->pick($row, ['created_date'], now()),
                'updated_date' => $this->pick($row, ['updated_date'], now()),
                'is_adm' => $this->toBoolean($this->pick($row, ['is_adm'], false)),
                'force_reset' => $this->toBoolean($this->pick($row, ['force_reset'], false)),
                'migrated' => $this->toBoolean($this->pick($row, ['migrated'], true)),
            ]);
        }

        $persona = $this->findPersona($codigo, $doc, $email);
        $isAdmin = $this->toBoolean($this->pick($row, ['is_superuser'], false))
            || $this->toBoolean($this->pick($row, ['is_staff'], false))
            || $this->toBoolean($this->pick($row, ['is_adm'], false));

        $this->syncUsuarioFidelidad([
            'oauth_sub' => $realOauthId ? (string) $realOauthId : null,
            'codigo_upeu' => $codigo,
            'username' => $username,
            'email' => $email,
            'nombres' => $persona ? $persona->nombres : $firstName,
            'apellidos' => $persona ? $persona->apellidos : $lastName,
            'tipo_usuario' => $persona ? ($persona->tipo_persona ?: 'alumno') : 'usuario',
            'sede' => $persona ? $persona->sede : null,
            'programa_academico' => $persona ? $persona->programa_academico : null,
            'rol' => $isAdmin ? 'ADMIN' : 'USER',
            'estado' => $this->toBoolean($this->pick($row, ['is_active', 'active', 'activo'], true)) ? 'ACTIVO' : 'INACTIVO',
            'es_admin_fidelidad' => $isAdmin,
            'origen_identidad' => 'csv_oauth_users',
            'metadata' => json_encode(['oauth_table' => $oauthTable, 'doc_number' => $doc, 'batch_id' => $this->batchId], JSON_UNESCAPED_UNICODE),
        ]);

        return $exists ? 'updated' : 'inserted';
    }

    protected function upsertOAuthTable($table, array $data)
    {
        $columns = $this->columns($table);
        $where = [];
        if (!empty($data['id']) && in_array('id', $columns, true)) {
            $where = ['id' => (int) $data['id']];
        } else {
            $where = ['username' => $data['username']];
        }
        $payload = $this->filterColumns($table, $data);
        DB::table($table)->updateOrInsert($where, $payload);
        $user = DB::table($table)->where($where)->first();
        return $user && isset($user->id) ? $user->id : ($data['id'] ?? null);
    }

    protected function syncUsuarioFidelidad(array $data): void
    {
        if (!Schema::hasTable('usuarios_fidelidad')) {
            return;
        }
        $where = [];
        if (!empty($data['oauth_sub'])) {
            $where = ['oauth_sub' => $data['oauth_sub']];
        } elseif (!empty($data['codigo_upeu'])) {
            $where = ['codigo_upeu' => $data['codigo_upeu']];
        } elseif (!empty($data['username'])) {
            $where = ['username' => $data['username']];
        } elseif (!empty($data['email'])) {
            $where = ['email' => $data['email']];
        } else {
            return;
        }
        $payload = $this->filterColumns('usuarios_fidelidad', $data);
        $payload['updated_at'] = now();
        if (in_array('created_at', $this->columns('usuarios_fidelidad'), true)) {
            $payload['created_at'] = now();
        }
        DB::table('usuarios_fidelidad')->updateOrInsert($where, $payload);
    }

    protected function findPersona($codigo, $doc, $email)
    {
        if (!Schema::hasTable('erp_personas')) {
            return null;
        }
        $q = DB::table('erp_personas');
        $q->where(function ($w) use ($codigo, $doc, $email) {
            if ($codigo) { $w->orWhere('codigo_upeu', $codigo); }
            if ($doc) { $w->orWhere('numero_documento', $doc); }
            if ($email) { $w->orWhere('email', $email); }
        });
        return $q->first();
    }

    protected function detectOAuthUserTable()
    {
        if ($this->oauthUserTable !== null) {
            return $this->oauthUserTable ?: null;
        }
        $candidates = ['auth_user', 'users', 'oauth_user', 'account_user', 'accounts_user', 'authentication_user', 'oauth2_user'];
        foreach ($candidates as $table) {
            if (Schema::hasTable($table)) {
                $cols = $this->columns($table);
                if (in_array('username', $cols, true) && in_array('password', $cols, true)) {
                    $this->oauthUserTable = $table;
                    return $table;
                }
            }
        }
        $rows = DB::select("SELECT table_name FROM information_schema.columns WHERE table_schema = 'public' AND column_name IN ('username', 'password', 'email') GROUP BY table_name HAVING COUNT(DISTINCT column_name) >= 2 ORDER BY table_name");
        foreach ($rows as $row) {
            $table = $row->table_name;
            $cols = $this->columns($table);
            if (in_array('username', $cols, true) && in_array('password', $cols, true)) {
                $this->oauthUserTable = $table;
                return $table;
            }
        }
        $this->oauthUserTable = false;
        return null;
    }

    protected function columns($table): array
    {
        if (!isset($this->columnsCache[$table])) {
            $rows = DB::select("SELECT column_name FROM information_schema.columns WHERE table_schema = 'public' AND table_name = ?", [$table]);
            $this->columnsCache[$table] = array_map(function ($row) { return $row->column_name; }, $rows);
        }
        return $this->columnsCache[$table];
    }

    protected function filterColumns($table, array $data): array
    {
        $columns = $this->columns($table);
        $out = [];
        foreach ($data as $key => $value) {
            if (in_array($key, $columns, true)) {
                $out[$key] = $value;
            }
        }
        return $out;
    }

    protected function updateProgress($processed, $inserted, $updated, $skipped, $errors): void
    {
        DB::table('identity_import_batches')->where('id', $this->batchId)->update([
            'processed_rows' => $processed,
            'inserted_rows' => $inserted,
            'updated_rows' => $updated,
            'skipped_rows' => $skipped,
            'error_rows' => $errors,
            'updated_at' => now(),
        ]);
    }

    protected function detectDelimiter($path): string
    {
        $line = '';
        $handle = fopen($path, 'r');
        if ($handle) {
            $line = fgets($handle) ?: '';
            fclose($handle);
        }
        return substr_count($line, ';') > substr_count($line, ',') ? ';' : ',';
    }

    protected function countRows($path, $delimiter): int
    {
        $count = 0;
        $handle = fopen($path, 'r');
        if (!$handle) { return 0; }
        while (($row = fgetcsv($handle, 0, $delimiter)) !== false) {
            if (!$this->isEmptyRow($row)) { $count++; }
        }
        fclose($handle);
        return max(0, $count - 1);
    }

    protected function combineRow(array $headers, array $data): array
    {
        $row = [];
        foreach ($headers as $index => $header) {
            if (!$header) { continue; }
            $row[$header] = isset($data[$index]) ? trim((string) $data[$index]) : null;
        }
        return $row;
    }

    protected function normalizeHeader($header): string
    {
        $header = preg_replace('/^\xEF\xBB\xBF/', '', (string) $header);
        $header = strtolower(trim($header));
        $header = strtr($header, ['á'=>'a','é'=>'e','í'=>'i','ó'=>'o','ú'=>'u','Á'=>'a','É'=>'e','Í'=>'i','Ó'=>'o','Ú'=>'u','ñ'=>'n','Ñ'=>'n']);
        $header = preg_replace('/[^a-z0-9]+/', '_', $header);
        return trim($header, '_');
    }

    protected function pick(array $row, array $keys, $default = null)
    {
        foreach ($keys as $key) {
            if (array_key_exists($key, $row) && $row[$key] !== null && $row[$key] !== '') {
                return $row[$key];
            }
        }
        return $default;
    }

    protected function isEmptyRow(array $row): bool
    {
        foreach ($row as $value) {
            if (trim((string) $value) !== '') { return false; }
        }
        return true;
    }

    protected function toBoolean($value): bool
    {
        if (is_bool($value)) { return $value; }
        $value = strtolower(trim((string) $value));
        return in_array($value, ['1','true','t','yes','y','si','s','activo','active'], true);
    }

    protected function syncSequences(): void
    {
        $tables = ['identity_import_batches', 'erp_personas', 'oauth_import_users', 'usuarios_fidelidad'];
        $oauthTable = $this->detectOAuthUserTable();
        if ($oauthTable) { $tables[] = $oauthTable; }
        foreach ($tables as $table) {
            try {
                if (Schema::hasTable($table) && in_array('id', $this->columns($table), true)) {
                    DB::statement("SELECT setval(pg_get_serial_sequence(?, 'id'), COALESCE((SELECT MAX(id) FROM {$table}), 1), true)", [$table]);
                }
            } catch (Exception $e) {
                // No detener importacion por secuencias.
            }
        }
    }
}
PHP

# 3) Controller Laravel
cat > apps/laravel/app/Http/Controllers/Api/Admin/IdentityImportController.php <<'PHP'
<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Jobs\ProcessIdentityImportCsvJob;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

class IdentityImportController extends Controller
{
    public function index()
    {
        $batches = DB::table('identity_import_batches')->orderByDesc('id')->limit(100)->get();
        return response()->json(['batches' => $batches, 'server_time' => now()->toIso8601String()]);
    }

    public function show($batch)
    {
        $item = DB::table('identity_import_batches')->where('id', $batch)->first();
        if (!$item) {
            return response()->json(['message' => 'Importacion no encontrada.'], 404);
        }
        $errors = DB::table('identity_import_batch_errors')->where('batch_id', $batch)->orderBy('id')->limit(300)->get();
        return response()->json(['batch' => $item, 'errors' => $errors]);
    }

    public function store(Request $request)
    {
        $request->validate([
            'tipo' => 'required|in:erp_personas,oauth_users',
            'file' => 'required|file|max:512000',
        ]);

        $file = $request->file('file');
        $storedName = now()->format('Ymd_His') . '_' . preg_replace('/[^A-Za-z0-9_.-]/', '_', $file->getClientOriginalName());
        $path = $file->storeAs('imports/identity', $storedName, 'local');
        $claims = $request->attributes->get('upeu_claims', []);
        $email = is_array($claims) ? ($claims['email'] ?? null) : null;

        $id = DB::table('identity_import_batches')->insertGetId([
            'tipo' => $request->input('tipo'),
            'status' => 'PENDING',
            'original_filename' => $file->getClientOriginalName(),
            'stored_filename' => $storedName,
            'disk_path' => $path,
            'created_by_email' => $email,
            'metadata' => json_encode(['size' => $file->getSize(), 'mime' => $file->getClientMimeType()], JSON_UNESCAPED_UNICODE),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        ProcessIdentityImportCsvJob::dispatch($id)->onConnection('database')->onQueue('imports');

        return response()->json([
            'ok' => true,
            'message' => 'Archivo recibido. El job fue enviado al worker.',
            'batch_id' => $id,
        ], 201);
    }

    public function jobsTable()
    {
        $jobs = collect();
        $failed = collect();

        if (Schema::hasTable('jobs')) {
            $jobs = DB::table('jobs')->orderByDesc('id')->limit(100)->get()->map(function ($job) {
                $payload = json_decode($job->payload ?? '{}', true) ?: [];
                $name = $payload['displayName'] ?? ($payload['data']['commandName'] ?? 'Job');
                return [
                    'id' => $job->id,
                    'queue' => $job->queue,
                    'attempts' => $job->attempts,
                    'name' => $name,
                    'status' => 'PENDING',
                    'available_at' => $this->epochToIso($job->available_at ?? null),
                    'created_at' => $this->epochToIso($job->created_at ?? null),
                ];
            });
        }

        if (Schema::hasTable('failed_jobs')) {
            $failed = DB::table('failed_jobs')->orderByDesc('id')->limit(50)->get()->map(function ($job) {
                $payload = json_decode($job->payload ?? '{}', true) ?: [];
                return [
                    'id' => $job->id,
                    'queue' => $job->queue ?? null,
                    'name' => $payload['displayName'] ?? 'Failed Job',
                    'status' => 'FAILED',
                    'failed_at' => $job->failed_at,
                    'exception' => mb_substr((string) $job->exception, 0, 700),
                ];
            });
        }

        return response()->json(['jobs' => $jobs, 'failed_jobs' => $failed, 'server_time' => now()->toIso8601String()]);
    }

    public function detectOAuth()
    {
        $rows = DB::select("SELECT c.table_name, string_agg(c.column_name, ', ' ORDER BY c.column_name) AS columns FROM information_schema.columns c WHERE c.table_schema = 'public' AND c.column_name IN ('id','username','password','email','first_name','last_name','is_active','is_staff','is_superuser') GROUP BY c.table_name HAVING COUNT(*) >= 3 ORDER BY c.table_name");
        return response()->json(['candidates' => $rows]);
    }

    protected function epochToIso($value)
    {
        if (!$value) { return null; }
        return Carbon::createFromTimestamp((int) $value)->toIso8601String();
    }
}
PHP

# 4) Rutas Laravel
python3 - <<'PY'
from pathlib import Path
p = Path('apps/laravel/routes/api.php')
txt = p.read_text()
use_line = "use App\\Http\\Controllers\\Api\\Admin\\IdentityImportController;\n"
if 'IdentityImportController' not in txt:
    if 'use Illuminate\\Support\\Facades\\Route;' in txt:
        txt = txt.replace('use Illuminate\\Support\\Facades\\Route;\n', use_line + 'use Illuminate\\Support\\Facades\\Route;\n')
    else:
        txt = use_line + txt
block = """
Route::prefix('admin/identity-import')->middleware(['oauth.upeu'])->group(function () {
    Route::get('/', [IdentityImportController::class, 'index']);
    Route::get('/jobs-table', [IdentityImportController::class, 'jobsTable']);
    Route::get('/detect-oauth', [IdentityImportController::class, 'detectOAuth']);
    Route::post('/upload', [IdentityImportController::class, 'store']);
    Route::get('/{batch}', [IdentityImportController::class, 'show'])->whereNumber('batch');
});
"""
if "admin/identity-import" not in txt:
    txt = txt.rstrip() + "\n\n" + block + "\n"
p.write_text(txt)
print('OK routes/api.php')
PY

# 5) React page
cat > apps/react/src/pages/admin/IdentityImportAdmin.tsx <<'TSX'
import React, { useEffect, useMemo, useState } from 'react';
import api from '../../services/api';

type Batch = {
  id: number;
  tipo: string;
  status: string;
  original_filename?: string;
  total_rows?: number;
  processed_rows?: number;
  inserted_rows?: number;
  updated_rows?: number;
  skipped_rows?: number;
  error_rows?: number;
  error_message?: string;
  created_at?: string;
};

type JobRow = {
  id: number;
  queue?: string;
  attempts?: number;
  name?: string;
  status?: string;
  created_at?: string;
  failed_at?: string;
  exception?: string;
};

export default function IdentityImportAdmin() {
  const [tipo, setTipo] = useState('erp_personas');
  const [file, setFile] = useState<File | null>(null);
  const [batches, setBatches] = useState<Batch[]>([]);
  const [jobs, setJobs] = useState<JobRow[]>([]);
  const [failedJobs, setFailedJobs] = useState<JobRow[]>([]);
  const [selected, setSelected] = useState<any | null>(null);
  const [oauthCandidates, setOauthCandidates] = useState<any[]>([]);
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(false);
  const [msg, setMsg] = useState<string | null>(null);
  const [err, setErr] = useState<string | null>(null);

  const hasRunning = useMemo(() => batches.some((b) => ['PENDING', 'RUNNING'].includes(b.status)), [batches]);

  async function refresh() {
    setLoading(true);
    try {
      const [bRes, jRes, oRes] = await Promise.all([
        api.get('/admin/identity-import'),
        api.get('/admin/identity-import/jobs-table'),
        api.get('/admin/identity-import/detect-oauth'),
      ]);
      setBatches(bRes.data?.batches || []);
      setJobs(jRes.data?.jobs || []);
      setFailedJobs(jRes.data?.failed_jobs || []);
      setOauthCandidates(oRes.data?.candidates || []);
    } catch (e: any) {
      setErr(e?.response?.data?.message || e.message || 'No se pudo cargar importaciones.');
    } finally {
      setLoading(false);
    }
  }

  async function upload() {
    if (!file) {
      setErr('Selecciona un archivo CSV.');
      return;
    }
    setBusy(true);
    setErr(null);
    setMsg(null);
    const form = new FormData();
    form.append('tipo', tipo);
    form.append('file', file);
    try {
      const res = await api.post('/admin/identity-import/upload', form, { headers: { 'Content-Type': 'multipart/form-data' } });
      setMsg(res.data?.message || 'CSV enviado al worker.');
      setFile(null);
      await refresh();
    } catch (e: any) {
      setErr(e?.response?.data?.message || e.message || 'No se pudo subir el CSV.');
    } finally {
      setBusy(false);
    }
  }

  async function openBatch(id: number) {
    try {
      const res = await api.get(`/admin/identity-import/${id}`);
      setSelected(res.data);
    } catch (e: any) {
      setErr(e?.response?.data?.message || e.message || 'No se pudo abrir el detalle.');
    }
  }

  useEffect(() => {
    refresh();
    const timer = window.setInterval(refresh, 2500);
    return () => window.clearInterval(timer);
  }, []);

  return (
    <div style={s.page}>
      <section style={s.card}>
        <div style={s.head}>
          <div>
            <h1 style={s.title}>Importación CSV de identidad</h1>
            <p style={s.sub}>Personas ERP y usuarios OAuth procesados por Job Laravel + worker con polling.</p>
          </div>
          <button style={s.refresh} onClick={refresh} disabled={loading}>{loading ? 'Actualizando...' : 'Actualizar'}</button>
        </div>

        <div style={s.grid}>
          <label style={s.field}>
            <span style={s.label}>Tipo de importación</span>
            <select value={tipo} onChange={(e) => setTipo(e.target.value)} style={s.input}>
              <option value="erp_personas">Personas ERP</option>
              <option value="oauth_users">Usuarios OAuth</option>
            </select>
          </label>

          <label style={s.field}>
            <span style={s.label}>Archivo CSV</span>
            <input type="file" accept=".csv,text/csv" onChange={(e) => setFile(e.target.files?.[0] || null)} style={s.input} />
          </label>

          <div style={{ display: 'flex', alignItems: 'end' }}>
            <button onClick={upload} disabled={busy} style={s.primary}>{busy ? 'Enviando...' : 'Importar CSV'}</button>
          </div>
        </div>

        {msg && <div style={s.ok}>{msg}</div>}
        {err && <div style={s.error}>{err}</div>}

        <div style={s.kpis}>
          <div style={s.kpi}><b>{batches.length}</b><span>Importaciones</span></div>
          <div style={s.kpi}><b>{batches.filter((b) => b.status === 'RUNNING').length}</b><span>En proceso</span></div>
          <div style={s.kpi}><b>{jobs.length}</b><span>Jobs pendientes</span></div>
          <div style={s.kpi}><b>{failedJobs.length}</b><span>Jobs fallidos</span></div>
        </div>

        {hasRunning && <div style={s.polling}>Polling activo cada 2.5s.</div>}
        <div style={s.note}><b>OAuth detectado:</b> {oauthCandidates.length > 0 ? oauthCandidates.map((x) => x.table_name).join(', ') : 'No se detectó tabla OAuth con username/password en esta BD.'}</div>
      </section>

      <section style={s.card}>
        <h2 style={s.sectionTitle}>Tabla de importaciones</h2>
        <div style={s.tableWrap}>
          <table style={s.table}>
            <thead><tr><th style={s.th}>ID</th><th style={s.th}>Tipo</th><th style={s.th}>Archivo</th><th style={s.th}>Estado</th><th style={s.th}>Progreso</th><th style={s.th}>Insert.</th><th style={s.th}>Actual.</th><th style={s.th}>Skip</th><th style={s.th}>Errores</th><th style={s.th}>Acción</th></tr></thead>
            <tbody>
              {batches.map((b) => {
                const total = Number(b.total_rows || 0);
                const processed = Number(b.processed_rows || 0);
                const pct = total > 0 ? Math.min(100, Math.round((processed / total) * 100)) : 0;
                return <tr key={b.id}>
                  <td style={s.td}>{b.id}</td><td style={s.td}>{b.tipo}</td><td style={s.td}>{b.original_filename}</td><td style={s.td}><span style={badge(b.status)}>{b.status}</span></td>
                  <td style={s.td}><div style={s.progressOuter}><div style={{ ...s.progressInner, width: `${pct}%` }} /></div><small>{processed}/{total} · {pct}%</small></td>
                  <td style={s.td}>{b.inserted_rows || 0}</td><td style={s.td}>{b.updated_rows || 0}</td><td style={s.td}>{b.skipped_rows || 0}</td><td style={s.td}>{b.error_rows || 0}</td>
                  <td style={s.td}><button style={s.linkBtn} onClick={() => openBatch(b.id)}>Detalle</button></td>
                </tr>;
              })}
              {batches.length === 0 && <tr><td style={s.empty} colSpan={10}>Sin importaciones registradas.</td></tr>}
            </tbody>
          </table>
        </div>
      </section>

      <section style={s.card}>
        <h2 style={s.sectionTitle}>Jobs pendientes</h2>
        <div style={s.tableWrap}>
          <table style={s.table}>
            <thead><tr><th style={s.th}>ID</th><th style={s.th}>Queue</th><th style={s.th}>Job</th><th style={s.th}>Intentos</th><th style={s.th}>Estado</th><th style={s.th}>Creado</th></tr></thead>
            <tbody>
              {jobs.map((j) => <tr key={j.id}><td style={s.td}>{j.id}</td><td style={s.td}>{j.queue}</td><td style={s.td}>{shortName(j.name)}</td><td style={s.td}>{j.attempts}</td><td style={s.td}><span style={badge(j.status || 'PENDING')}>{j.status || 'PENDING'}</span></td><td style={s.td}>{fmt(j.created_at)}</td></tr>)}
              {jobs.length === 0 && <tr><td style={s.empty} colSpan={6}>No hay jobs pendientes.</td></tr>}
            </tbody>
          </table>
        </div>
      </section>

      {failedJobs.length > 0 && <section style={s.card}><h2 style={s.sectionTitle}>Jobs fallidos</h2><pre style={s.pre}>{JSON.stringify(failedJobs, null, 2)}</pre></section>}
      {selected && <section style={s.card}><h2 style={s.sectionTitle}>Detalle batch #{selected.batch?.id}</h2><pre style={s.pre}>{JSON.stringify(selected.batch, null, 2)}</pre><h3 style={s.sectionTitle}>Errores de filas</h3><pre style={s.pre}>{JSON.stringify(selected.errors || [], null, 2)}</pre></section>}
    </div>
  );
}

function shortName(name?: string) { if (!name) return '-'; return name.split('\\').pop() || name; }
function fmt(value?: string) { if (!value) return '-'; try { return new Date(value).toLocaleString(); } catch { return value; } }
function badge(status: string): React.CSSProperties {
  const base: React.CSSProperties = { display: 'inline-block', padding: '4px 9px', borderRadius: 999, fontSize: 11, fontWeight: 900, letterSpacing: '.03em' };
  if (status === 'COMPLETED') return { ...base, background: '#DCFCE7', color: '#166534' };
  if (status === 'RUNNING') return { ...base, background: '#DBEAFE', color: '#1E40AF' };
  if (status === 'FAILED') return { ...base, background: '#FEE2E2', color: '#991B1B' };
  return { ...base, background: '#FEF3C7', color: '#92400E' };
}
const s: Record<string, React.CSSProperties> = {
  page: { display: 'grid', gap: 18 },
  card: { background: '#FFFFFF', border: '1px solid #E5E7EB', borderRadius: 18, padding: 22, boxShadow: '0 14px 34px rgba(15,23,42,.06)' },
  head: { display: 'flex', justifyContent: 'space-between', gap: 16, alignItems: 'start' },
  title: { margin: 0, color: '#0C2340', fontSize: 26, fontWeight: 900 },
  sub: { margin: '6px 0 0', color: '#64748B' },
  grid: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(240px,1fr))', gap: 14, marginTop: 18 },
  field: { display: 'grid', gap: 7 }, label: { fontSize: 11, fontWeight: 900, color: '#64748B', textTransform: 'uppercase' },
  input: { minHeight: 42, border: '1px solid #CBD5E1', borderRadius: 10, padding: '8px 10px', background: '#FFFFFF' },
  primary: { height: 42, border: 0, borderRadius: 10, background: '#1E3A8A', color: '#FFFFFF', padding: '0 18px', fontWeight: 900 },
  refresh: { border: '1px solid #CBD5E1', borderRadius: 10, background: '#FFFFFF', color: '#1E3A8A', padding: '9px 12px', fontWeight: 800 },
  ok: { marginTop: 14, background: '#ECFDF5', border: '1px solid #A7F3D0', color: '#065F46', padding: 12, borderRadius: 12, fontWeight: 700 },
  error: { marginTop: 14, background: '#FEF2F2', border: '1px solid #FECACA', color: '#991B1B', padding: 12, borderRadius: 12, fontWeight: 700 },
  polling: { marginTop: 14, background: '#EFF6FF', border: '1px solid #BFDBFE', color: '#1D4ED8', padding: 12, borderRadius: 12, fontWeight: 700 },
  note: { marginTop: 14, background: '#F8FAFC', border: '1px solid #E2E8F0', color: '#334155', padding: 12, borderRadius: 12 },
  kpis: { display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(160px,1fr))', gap: 12, marginTop: 18 },
  kpi: { background: '#F8FAFC', border: '1px solid #E2E8F0', borderRadius: 14, padding: 14, display: 'grid', gap: 4 },
  sectionTitle: { margin: '0 0 12px', color: '#0F172A', fontSize: 18 }, tableWrap: { overflowX: 'auto' }, table: { width: '100%', borderCollapse: 'collapse', fontSize: 13 },
  th: { textAlign: 'left', padding: 10, borderBottom: '1px solid #E2E8F0', color: '#475569', background: '#F8FAFC' },
  td: { padding: 10, borderBottom: '1px solid #F1F5F9', verticalAlign: 'top' }, empty: { padding: 18, textAlign: 'center', color: '#64748B' },
  linkBtn: { border: '1px solid #CBD5E1', borderRadius: 8, background: '#FFFFFF', color: '#1E3A8A', padding: '6px 10px', fontWeight: 800 },
  progressOuter: { width: 140, height: 8, background: '#E2E8F0', borderRadius: 999, overflow: 'hidden', marginBottom: 4 }, progressInner: { height: '100%', background: '#1E3A8A', borderRadius: 999 },
  pre: { background: '#0F172A', color: '#E2E8F0', padding: 14, borderRadius: 12, overflowX: 'auto', fontSize: 12 },
};
TSX

# 6) App and layout patch
python3 - <<'PY'
from pathlib import Path
p = Path('apps/react/src/App.tsx')
txt = p.read_text()
if "IdentityImportAdmin" not in txt:
    anchor = "import TemaAdmin from './pages/admin/TemaAdmin';"
    if anchor in txt:
        txt = txt.replace(anchor, anchor + "\nimport IdentityImportAdmin from './pages/admin/IdentityImportAdmin';")
    else:
        lines = txt.splitlines()
        idx = 0
        for i, line in enumerate(lines):
            if line.startswith('import '): idx = i + 1
        lines.insert(idx, "import IdentityImportAdmin from './pages/admin/IdentityImportAdmin';")
        txt = '\n'.join(lines) + '\n'
if 'path="importacion-identidad"' not in txt:
    route_block = """              <Route path="importacion-identidad" element={<IdentityImportAdmin />} />
              <Route path="identity-import" element={<IdentityImportAdmin />} />
              <Route path="importacion" element={<IdentityImportAdmin />} />
              <Route path="importar-personas" element={<IdentityImportAdmin />} />
              <Route path="importar-usuarios" element={<IdentityImportAdmin />} />"""
    marker = '              <Route path="apariencia" element={<TemaAdmin />} />'
    if marker in txt:
        txt = txt.replace(marker, marker + '\n' + route_block)
    else:
        marker2 = '            </Route>'
        txt = txt.replace(marker2, route_block + '\n' + marker2, 1)
p.write_text(txt)
PY

cat > apps/react/src/components/layout/LayoutAdmin.tsx <<'TSX'
import { NavLink, Outlet } from 'react-router-dom';
import { useAuth } from '../../context/AuthContext';

const items = [
  { to: '/admin', label: 'Dashboard' },
  { to: '/admin/catalogo', label: 'Catálogo' },
  { to: '/admin/importacion-identidad', label: 'Importación CSV' },
  { to: '/admin/reglas', label: 'Reglas de acumulación' },
  { to: '/admin/actividades', label: 'Actividades de puntos' },
  { to: '/admin/fraude', label: 'Prevención de fraude' },
  { to: '/admin/segmentos', label: 'Segmentos' },
  { to: '/admin/apariencia', label: 'Apariencia' },
];

export default function LayoutAdmin() {
  const { logout } = useAuth();
  return (
    <div style={estilos.contenedor}>
      <header style={estilos.header}>
        <div><strong style={estilos.marca}>UPeU Fidelidad</strong><span style={estilos.marcaSub}> · Panel administrador</span></div>
        <nav style={estilos.nav}>
          {items.map((item) => (
            <NavLink key={item.to} to={item.to} end={item.to === '/admin'} style={({ isActive }) => ({ ...estilos.navItem, ...(isActive ? estilos.navItemActivo : {}) })}>{item.label}</NavLink>
          ))}
        </nav>
        <div style={{ display: 'flex', gap: '0.8rem' }}><NavLink to="/" style={estilos.volver}>← Vista usuario</NavLink><button onClick={logout} style={estilos.botonSalir}>Salir</button></div>
      </header>
      <main style={estilos.contenido}><Outlet /></main>
    </div>
  );
}

const estilos: Record<string, React.CSSProperties> = {
  contenedor: { minHeight: '100vh', background: 'var(--page-bg)' },
  header: { display: 'flex', alignItems: 'center', gap: '1.6rem', padding: '1rem 2rem', background: 'var(--header-bg)', color: '#fff', position: 'sticky', top: 0, zIndex: 10, flexWrap: 'wrap' },
  marca: { fontFamily: 'var(--font-display)' }, marcaSub: { fontSize: '0.8rem', opacity: 0.7 },
  nav: { display: 'flex', gap: '0.3rem', flex: 1, flexWrap: 'wrap' },
  navItem: { padding: '0.5rem 0.9rem', borderRadius: 'var(--radius-sm)', fontSize: '0.85rem', color: 'rgba(255,255,255,0.75)', textDecoration: 'none' },
  navItemActivo: { background: 'rgba(255,255,255,0.12)', color: '#fff' },
  volver: { fontSize: '0.8rem', color: 'var(--oro-500)', alignSelf: 'center', textDecoration: 'none' },
  botonSalir: { background: 'transparent', border: '1px solid rgba(255,255,255,0.3)', color: '#fff', padding: '0.4rem 0.9rem', borderRadius: 'var(--radius-sm)', fontSize: '0.8rem' },
  contenido: { padding: '2rem 2.4rem' },
};
TSX

# 7) Worker override, using detected Laravel workdir
cat > docker-compose.import-worker.override.yml <<YAML
services:
  laravel:
    volumes:
      - ./logs/laravel:${LARAVEL_WORKDIR}/storage/logs
      - ./apps/laravel/storage/app:${LARAVEL_WORKDIR}/storage/app

  laravel-import-worker:
    build:
      context: ./apps/laravel
    container_name: fidelidad_laravel_import_worker_dev
    restart: unless-stopped
    env_file:
      - ./apps/laravel/.env
    environment:
      TZ: America/Lima
      DB_CONNECTION: pgsql
      DB_HOST: postgres
      DB_PORT: 5432
      DB_DATABASE: \\${POSTGRES_DB:-upeu_fidelidad}
      DB_USERNAME: \\${POSTGRES_USER:-fidelidad_user}
      DB_PASSWORD: \\${POSTGRES_PASSWORD:-fidelidad_pass_dev}
      CACHE_DRIVER: file
      SESSION_DRIVER: file
      QUEUE_CONNECTION: database
    working_dir: ${LARAVEL_WORKDIR}
    command: sh -lc "php artisan queue:work database --queue=imports --tries=3 --timeout=1800 --sleep=2 --memory=512"
    volumes:
      - ./logs/laravel:${LARAVEL_WORKDIR}/storage/logs
      - ./apps/laravel/storage/app:${LARAVEL_WORKDIR}/storage/app
    depends_on:
      - laravel
      - postgres
YAML

COMPOSE_FILES="$COMPOSE_FILES -f docker-compose.import-worker.override.yml"
sudo chmod -R 777 apps/laravel/storage logs/laravel || true

echo "== 2/8 Validando rutas React =="
grep -R "IdentityImportAdmin\|importacion-identidad" -n apps/react/src/App.tsx apps/react/src/components/layout/LayoutAdmin.tsx apps/react/src/pages/admin/IdentityImportAdmin.tsx || true

echo "== 3/8 Build Laravel y React =="
sudo docker compose $COMPOSE_FILES build laravel react

echo "== 4/8 Levantando servicios =="
sudo docker compose $COMPOSE_FILES up -d postgres redis django-oauth laravel react proxy

echo "== 5/8 Limpiando Laravel cache =="
sudo docker compose $COMPOSE_FILES exec -T laravel php artisan optimize:clear || true

echo "== 6/8 Levantando worker importaciones =="
sudo docker compose $COMPOSE_FILES up -d --force-recreate laravel laravel-import-worker react proxy

echo "== 7/8 Verificando tablas y OAuth =="
sudo docker compose exec -T "$POSTGRES_SERVICE" bash -lc '
DB="${POSTGRES_DB:-upeu_fidelidad}"
USER="${POSTGRES_USER:-fidelidad_user}"
echo "Tablas principales:"
psql -U "$USER" -d "$DB" -c "SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' AND table_name IN ('identity_import_batches','identity_import_batch_errors','erp_personas','oauth_import_users','usuarios_fidelidad','jobs','failed_jobs') ORDER BY table_name;"
echo "Candidatas OAuth:"
psql -U "$USER" -d "$DB" -c "SELECT c.table_name, string_agg(c.column_name, ', ' ORDER BY c.column_name) AS columns FROM information_schema.columns c WHERE c.table_schema = 'public' AND c.column_name IN ('id','username','password','email','first_name','last_name','is_active','is_staff','is_superuser') GROUP BY c.table_name HAVING COUNT(*) >= 3 ORDER BY c.table_name;"
'

echo "== 8/8 Estado Compose =="
sudo docker compose $COMPOSE_FILES ps

echo ""
echo "========================================================"
echo " LISTO"
echo " URL: http://18.222.166.140:39080/admin/importacion-identidad"
echo " Logs worker:"
echo " sudo docker compose $COMPOSE_FILES logs -f laravel-import-worker"
echo " Backup: $BACKUP_DIR"
echo "========================================================"
