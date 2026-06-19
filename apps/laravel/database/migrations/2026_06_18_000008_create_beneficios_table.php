<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateBeneficiosTable extends Migration
{
    public function up()
    {
        Schema::create('beneficios', function (Blueprint $table) {
            $table->id();
            $table->foreignId('categoria_id')->constrained('categorias_beneficio');
            $table->foreignId('marca_id')->constrained('marcas');
            $table->string('nombre', 200);
            $table->string('slug', 200)->unique();
            $table->text('descripcion')->nullable();
            $table->string('imagen_url')->nullable();
            $table->enum('tipo', ['digital', 'fisico'])->default('digital');
            $table->enum('modo_canje', ['puntos', 'mixto'])->default('puntos');
            $table->unsignedInteger('puntos_requeridos');
            $table->decimal('precio_efectivo_complemento', 10, 2)->default(0)
                ->comment('Monto en efectivo a pagar si el canje es mixto');
            $table->integer('stock')->default(0);
            $table->boolean('stock_ilimitado')->default(false);
            $table->date('vigencia_inicio')->nullable();
            $table->date('vigencia_fin')->nullable();
            $table->string('segmento_objetivo', 100)->nullable();
            $table->foreignId('nivel_minimo_requerido')->nullable()->constrained('niveles_fidelidad')->nullOnDelete();
            $table->boolean('activo')->default(true);
            $table->boolean('destacado')->default(false);
            $table->decimal('tasa_breakage_estimada', 5, 2)->default(0)
                ->comment('% estimado de puntos emitidos para este beneficio que nunca se canjearán');
            $table->timestamps();

            $table->index(['activo', 'categoria_id']);
            $table->index(['activo', 'marca_id']);
            $table->index('puntos_requeridos');
        });
    }

    public function down()
    {
        Schema::dropIfExists('beneficios');
    }
}
