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
