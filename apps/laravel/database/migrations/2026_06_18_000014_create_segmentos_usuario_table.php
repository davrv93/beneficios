<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateSegmentosUsuarioTable extends Migration
{
    public function up()
    {
        Schema::create('segmentos_usuario', function (Blueprint $table) {
            $table->id();
            $table->string('nombre', 150);
            $table->string('slug', 150)->unique();
            $table->text('descripcion')->nullable();
            $table->json('criterio_json')->nullable()
                ->comment('Criterio de segmentación dinámica, ej: {"inactividad_dias": 60}');
            $table->boolean('es_dinamico')->default(false);
            $table->boolean('activo')->default(true);
            $table->timestamps();
        });

        Schema::create('segmento_usuario_miembros', function (Blueprint $table) {
            $table->id();
            $table->foreignId('segmento_id')->constrained('segmentos_usuario')->cascadeOnDelete();
            $table->foreignId('usuario_id')->constrained('usuarios_fidelidad')->cascadeOnDelete();
            $table->timestamps();

            $table->unique(['segmento_id', 'usuario_id']);
        });
    }

    public function down()
    {
        Schema::dropIfExists('segmento_usuario_miembros');
        Schema::dropIfExists('segmentos_usuario');
    }
}
