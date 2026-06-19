<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateNivelesFidelidadTable extends Migration
{
    public function up()
    {
        Schema::create('niveles_fidelidad', function (Blueprint $table) {
            $table->id();
            $table->string('nombre', 50);
            $table->string('slug', 50)->unique();
            $table->unsignedInteger('orden');
            $table->unsignedInteger('puntos_minimos_anuales');
            $table->string('color_hex', 7)->default('#999999');
            $table->string('icono', 50)->nullable();
            $table->text('beneficios_descripcion')->nullable();
            $table->decimal('multiplicador_acumulacion', 4, 2)->default(1.00);
            $table->boolean('activo')->default(true);
            $table->timestamps();
        });
    }

    public function down()
    {
        Schema::dropIfExists('niveles_fidelidad');
    }
}
