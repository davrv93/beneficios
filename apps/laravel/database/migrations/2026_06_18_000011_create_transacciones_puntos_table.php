<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateTransaccionesPuntosTable extends Migration
{
    public function up()
    {
        Schema::create('transacciones_puntos', function (Blueprint $table) {
            $table->id();
            $table->foreignId('usuario_id')->constrained('usuarios_fidelidad');
            $table->enum('tipo', ['acumulacion', 'canje', 'expiracion', 'ajuste', 'reversa']);
            $table->integer('puntos')->comment('Positivo en acumulacion/ajuste+, negativo en canje/expiracion/ajuste-');
            $table->unsignedInteger('puntos_restantes')->default(0)
                ->comment('Solo relevante en acumulacion: cuánto de este lote no se ha consumido (para FIFO de expiración)');
            $table->string('origen', 50)->nullable()->comment('pos, manual_admin, mision, bienvenida, etc');
            $table->string('referencia_externa', 100)->nullable();
            $table->foreignId('regla_acumulacion_id')->nullable()->constrained('reglas_acumulacion')->nullOnDelete();
            $table->foreignId('canje_id')->nullable()->constrained('canjes')->nullOnDelete();
            $table->string('descripcion', 255)->nullable();
            $table->timestamp('fecha_expiracion')->nullable();
            $table->json('metadata')->nullable();
            $table->timestamps();

            $table->index(['usuario_id', 'tipo']);
            $table->index(['usuario_id', 'tipo', 'puntos_restantes', 'fecha_expiracion'], 'idx_fifo_expiracion');
            $table->index('fecha_expiracion');
        });
    }

    public function down()
    {
        Schema::dropIfExists('transacciones_puntos');
    }
}
