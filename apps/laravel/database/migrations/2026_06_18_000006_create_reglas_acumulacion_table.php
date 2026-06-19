<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateReglasAcumulacionTable extends Migration
{
    public function up()
    {
        Schema::create('reglas_acumulacion', function (Blueprint $table) {
            $table->id();
            $table->string('nombre', 150);
            $table->decimal('ratio_puntos_por_moneda', 8, 4)->default(1.0000)
                ->comment('Cuántos puntos por cada unidad de moneda (S/) gastada');
            $table->decimal('multiplicador', 4, 2)->default(1.00)
                ->comment('Multiplicador de campaña, ej 2.00 = x2 puntos');
            $table->foreignId('categoria_id')->nullable()->constrained('categorias_beneficio')->nullOnDelete();
            $table->foreignId('marca_id')->nullable()->constrained('marcas')->nullOnDelete();
            $table->string('segmento_objetivo', 100)->nullable();
            $table->json('dias_semana_aplicable')->nullable()
                ->comment('Ej: ["saturday","sunday"]. Null = todos los días');
            $table->timestamp('vigencia_inicio')->nullable();
            $table->timestamp('vigencia_fin')->nullable();
            $table->unsignedSmallInteger('prioridad')->default(0)
                ->comment('Mayor prioridad gana cuando varias reglas aplican simultáneamente');
            $table->boolean('activo')->default(true);
            $table->timestamps();

            $table->index(['activo', 'prioridad']);
        });
    }

    public function down()
    {
        Schema::dropIfExists('reglas_acumulacion');
    }
}
