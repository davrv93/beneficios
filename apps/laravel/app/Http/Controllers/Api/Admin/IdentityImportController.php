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
