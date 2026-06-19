<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateUsuariosNivelesTable extends Migration
{
    public function up()
    {
        Schema::create('usuarios_niveles', function (Blueprint $table) {
            $table->id();
            $table->foreignId('usuario_id')->unique()->constrained('usuarios_fidelidad')->cascadeOnDelete();
            $table->foreignId('nivel_id')->constrained('niveles_fidelidad');
            $table->unsignedInteger('puntos_ventana_anual')->default(0);
            $table->date('periodo_inicio');
            $table->date('periodo_fin');
            $table->timestamps();
        });
    }

    public function down()
    {
        Schema::dropIfExists('usuarios_niveles');
    }
}
