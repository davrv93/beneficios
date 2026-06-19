<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateUsuariosFidelidadTable extends Migration
{
    public function up()
    {
        Schema::create('usuarios_fidelidad', function (Blueprint $table) {
            $table->id();
            $table->string('oauth_sub')->unique()->comment('sub del token OAuth de Django (id usuario Django)');
            $table->string('codigo_upeu', 20)->unique()->nullable();
            $table->string('username')->nullable();
            $table->string('email')->nullable();
            $table->string('nombres')->default('');
            $table->string('apellidos')->default('');
            $table->enum('tipo_usuario', ['estudiante', 'egresado', 'colaborador', 'externo'])->default('estudiante');
            $table->string('sede', 100)->default('Lima');
            $table->string('programa_academico', 150)->default('');
            $table->boolean('es_admin_fidelidad')->default(false);
            $table->timestamp('ultimo_acceso')->nullable();
            $table->decimal('latitud_actual', 10, 7)->nullable();
            $table->decimal('longitud_actual', 10, 7)->nullable();
            $table->timestamp('ubicacion_actualizada_en')->nullable();
            $table->timestamps();

            $table->index(['tipo_usuario', 'sede']);
        });
    }

    public function down()
    {
        Schema::dropIfExists('usuarios_fidelidad');
    }
}
