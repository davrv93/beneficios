<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateMisionesTable extends Migration
{
    public function up()
    {
        Schema::create('misiones', function (Blueprint $table) {
            $table->id();
            $table->string('nombre', 200);
            $table->text('descripcion')->nullable();
            $table->enum('tipo', ['compras_count', 'puntos_acumulados', 'canjes_count', 'categoria_especifica']);
            $table->unsignedInteger('meta_valor');
            $table->foreignId('categoria_objetivo_id')->nullable()->constrained('categorias_beneficio')->nullOnDelete();
            $table->unsignedInteger('puntos_recompensa');
            $table->date('periodo_inicio')->nullable();
            $table->date('periodo_fin')->nullable();
            $table->string('segmento_objetivo', 100)->nullable();
            $table->boolean('activo')->default(true);
            $table->timestamps();
        });

        Schema::create('usuarios_misiones', function (Blueprint $table) {
            $table->id();
            $table->foreignId('usuario_id')->constrained('usuarios_fidelidad')->cascadeOnDelete();
            $table->foreignId('mision_id')->constrained('misiones')->cascadeOnDelete();
            $table->unsignedInteger('progreso_actual')->default(0);
            $table->boolean('completada')->default(false);
            $table->timestamp('completada_en')->nullable();
            $table->boolean('recompensa_otorgada')->default(false);
            $table->timestamps();

            $table->unique(['usuario_id', 'mision_id']);
        });
    }

    public function down()
    {
        Schema::dropIfExists('usuarios_misiones');
        Schema::dropIfExists('misiones');
    }
}
