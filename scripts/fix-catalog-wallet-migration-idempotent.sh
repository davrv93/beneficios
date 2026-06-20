#!/usr/bin/env bash
set -euo pipefail

MIG="apps/laravel/database/migrations/2026_06_19_000030_intelligent_catalog_wallet_gamification.php"
BACKUP="${MIG}.bak.$(date +%Y%m%d_%H%M%S)"

echo "== Fix migración catálogo/wallet/puntos idempotente =="
echo "Archivo: $MIG"

if [ ! -f "$MIG" ]; then
  echo "ERROR: no existe $MIG"
  exit 1
fi

cp "$MIG" "$BACKUP"
echo "Backup: $BACKUP"

cat > "$MIG" <<'PHP'
<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

class IntelligentCatalogWalletGamification extends Migration
{
    public function up()
    {
        // Columnas idempotentes PostgreSQL. Evita Duplicate column si el script se ejecutó parcialmente.
        DB::statement("ALTER TABLE categorias_beneficio ADD COLUMN IF NOT EXISTS grupo_catalogo VARCHAR(60) NULL");
        DB::statement("ALTER TABLE categorias_beneficio ADD COLUMN IF NOT EXISTS descripcion TEXT NULL");
        DB::statement("CREATE INDEX IF NOT EXISTS categorias_beneficio_grupo_catalogo_idx ON categorias_beneficio (grupo_catalogo)");

        DB::statement("ALTER TABLE marcas ADD COLUMN IF NOT EXISTS tipo_proveedor VARCHAR(60) NOT NULL DEFAULT 'externo'");
        DB::statement("CREATE INDEX IF NOT EXISTS marcas_tipo_proveedor_idx ON marcas (tipo_proveedor)");

        DB::statement("ALTER TABLE tiendas_fisicas ADD COLUMN IF NOT EXISTS campus VARCHAR(80) NULL");
        DB::statement("ALTER TABLE tiendas_fisicas ADD COLUMN IF NOT EXISTS referencia_campus VARCHAR(160) NULL");
        DB::statement("ALTER TABLE tiendas_fisicas ADD COLUMN IF NOT EXISTS horario VARCHAR(160) NULL");
        DB::statement("ALTER TABLE tiendas_fisicas ADD COLUMN IF NOT EXISTS telefono VARCHAR(50) NULL");
        DB::statement("ALTER TABLE tiendas_fisicas ADD COLUMN IF NOT EXISTS metadata JSONB NULL");
        DB::statement("CREATE INDEX IF NOT EXISTS tiendas_fisicas_campus_idx ON tiendas_fisicas (campus)");

        DB::statement("ALTER TABLE beneficios ADD COLUMN IF NOT EXISTS subtitulo VARCHAR(180) NULL");
        DB::statement("ALTER TABLE beneficios ADD COLUMN IF NOT EXISTS etiquetas JSONB NULL");
        DB::statement("ALTER TABLE beneficios ADD COLUMN IF NOT EXISTS es_recompensa_universidad BOOLEAN NOT NULL DEFAULT FALSE");
        DB::statement("ALTER TABLE beneficios ADD COLUMN IF NOT EXISTS tipo_recompensa_universidad VARCHAR(80) NULL");
        DB::statement("ALTER TABLE beneficios ADD COLUMN IF NOT EXISTS campus VARCHAR(80) NULL");
        DB::statement("ALTER TABLE beneficios ADD COLUMN IF NOT EXISTS prioridad_geo SMALLINT NOT NULL DEFAULT 50");
        DB::statement("ALTER TABLE beneficios ADD COLUMN IF NOT EXISTS metadata JSONB NULL");
        DB::statement("CREATE INDEX IF NOT EXISTS beneficios_es_recompensa_universidad_idx ON beneficios (es_recompensa_universidad)");
        DB::statement("CREATE INDEX IF NOT EXISTS beneficios_tipo_recompensa_universidad_idx ON beneficios (tipo_recompensa_universidad)");
        DB::statement("CREATE INDEX IF NOT EXISTS beneficios_campus_idx ON beneficios (campus)");
        DB::statement("CREATE INDEX IF NOT EXISTS beneficios_prioridad_geo_idx ON beneficios (prioridad_geo)");

        DB::statement("ALTER TABLE transacciones_puntos ADD COLUMN IF NOT EXISTS ciclo_academico VARCHAR(20) NULL");
        DB::statement("ALTER TABLE transacciones_puntos ADD COLUMN IF NOT EXISTS caduca_semestre BOOLEAN NOT NULL DEFAULT TRUE");
        DB::statement("CREATE INDEX IF NOT EXISTS transacciones_puntos_ciclo_academico_idx ON transacciones_puntos (ciclo_academico)");
        DB::statement("CREATE INDEX IF NOT EXISTS transacciones_puntos_caduca_semestre_idx ON transacciones_puntos (caduca_semestre)");

        if (!Schema::hasTable('acciones_puntos')) {
            Schema::create('acciones_puntos', function (Blueprint $table) {
                $table->id();
                $table->string('codigo', 80)->unique();
                $table->string('nombre', 180);
                $table->text('descripcion')->nullable();
                $table->string('tipo_esfuerzo', 60)->default('app')->index();
                $table->unsignedInteger('puntos_base');
                $table->string('frecuencia_limite', 30)->default('daily')->index();
                $table->unsignedInteger('max_por_periodo')->default(1);
                $table->boolean('requiere_validacion')->default(false);
                $table->boolean('activo')->default(true)->index();
                $table->jsonb('metadata')->nullable();
                $table->timestamps();
            });
        }

        if (!Schema::hasTable('eventos_puntos')) {
            Schema::create('eventos_puntos', function (Blueprint $table) {
                $table->id();
                $table->foreignId('usuario_id')->constrained('usuarios_fidelidad')->cascadeOnDelete();
                $table->string('accion_codigo', 80)->index();
                $table->string('referencia', 180);
                $table->integer('valor')->default(1);
                $table->integer('puntos_otorgados')->default(0);
                $table->string('estado', 30)->default('aplicado')->index();
                $table->timestamp('aplicado_en')->nullable();
                $table->jsonb('metadata')->nullable();
                $table->timestamps();

                $table->unique(['usuario_id', 'accion_codigo', 'referencia'], 'eventos_puntos_unique_ref');
            });
        }

        if (!Schema::hasTable('beneficio_reviews')) {
            Schema::create('beneficio_reviews', function (Blueprint $table) {
                $table->id();
                $table->foreignId('usuario_id')->constrained('usuarios_fidelidad')->cascadeOnDelete();
                $table->foreignId('beneficio_id')->constrained('beneficios')->cascadeOnDelete();
                $table->unsignedTinyInteger('estrellas');
                $table->text('comentario')->nullable();
                $table->boolean('puntos_otorgados')->default(false);
                $table->timestamps();

                $table->unique(['usuario_id', 'beneficio_id']);
            });
        }

        // Normalización no destructiva de categorías solicitadas por negocio.
        DB::table('categorias_beneficio')->updateOrInsert(
            ['slug' => 'alimentacion'],
            ['nombre' => 'Alimentación', 'icono' => 'utensils', 'orden' => 1, 'activo' => true, 'grupo_catalogo' => 'alimentacion', 'updated_at' => now(), 'created_at' => now()]
        );

        DB::table('categorias_beneficio')->updateOrInsert(
            ['slug' => 'salud'],
            ['nombre' => 'Salud', 'icono' => 'heart-pulse', 'orden' => 2, 'activo' => true, 'grupo_catalogo' => 'salud', 'updated_at' => now(), 'created_at' => now()]
        );

        DB::table('categorias_beneficio')->updateOrInsert(
            ['slug' => 'educacion'],
            ['nombre' => 'Educación', 'icono' => 'graduation-cap', 'orden' => 3, 'activo' => true, 'grupo_catalogo' => 'educacion', 'updated_at' => now(), 'created_at' => now()]
        );

        DB::table('categorias_beneficio')->updateOrInsert(
            ['slug' => 'tecnologia'],
            ['nombre' => 'Tecnología', 'icono' => 'laptop', 'orden' => 4, 'activo' => true, 'grupo_catalogo' => 'tecnologia', 'updated_at' => now(), 'created_at' => now()]
        );

        DB::table('categorias_beneficio')->whereIn('slug', ['restaurantes'])->update(['grupo_catalogo' => 'alimentacion']);
        DB::table('categorias_beneficio')->whereIn('slug', ['salud-bienestar'])->update(['grupo_catalogo' => 'salud']);
        DB::table('categorias_beneficio')->whereIn('slug', ['educacion-continua', 'libreria-utiles'])->update(['grupo_catalogo' => 'educacion']);
    }

    public function down()
    {
        // No destructivo para proteger data ya importada y configurada.
        // Si necesitas rollback real, hacerlo manual y con backup previo.
    }
}
PHP

echo "== Validando sintaxis PHP =="
docker compose exec -T laravel php -l "database/migrations/2026_06_19_000030_intelligent_catalog_wallet_gamification.php"

echo "== Limpiando migración fallida si quedó estado parcial =="
docker compose exec -T postgres psql -U "${POSTGRES_USER:-fidelidad_user}" -d "${POSTGRES_DB:-upeu_fidelidad}" -c "
DELETE FROM migrations
WHERE migration = '2026_06_19_000030_intelligent_catalog_wallet_gamification';
" || true

echo "== Ejecutando migraciones =="
docker compose exec -T laravel php artisan migrate --force

echo "== Seeders funcionales =="
docker compose exec -T laravel php artisan db:seed --class=AccionPuntosSeeder --force || true
docker compose exec -T laravel php artisan db:seed --class=RecompensaUniversidadSeeder --force || true
docker compose exec -T laravel php artisan optimize:clear || true

echo "== Verificación de columnas =="
docker compose exec -T postgres psql -U "${POSTGRES_USER:-fidelidad_user}" -d "${POSTGRES_DB:-upeu_fidelidad}" -c "
SELECT column_name
FROM information_schema.columns
WHERE table_name = 'categorias_beneficio'
  AND column_name IN ('grupo_catalogo', 'descripcion')
ORDER BY column_name;
"

echo "== Conteos =="
docker compose exec -T postgres psql -U "${POSTGRES_USER:-fidelidad_user}" -d "${POSTGRES_DB:-upeu_fidelidad}" -c "
SELECT 'acciones_puntos' AS tabla, COUNT(*) FROM acciones_puntos
UNION ALL
SELECT 'eventos_puntos', COUNT(*) FROM eventos_puntos
UNION ALL
SELECT 'beneficio_reviews', COUNT(*) FROM beneficio_reviews;
"

echo "LISTO: migración catálogo/wallet/puntos corregida sin borrar data."
