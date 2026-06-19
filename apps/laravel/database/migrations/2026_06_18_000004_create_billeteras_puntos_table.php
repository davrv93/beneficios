<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateBilleterasPuntosTable extends Migration
{
    public function up()
    {
        Schema::create('billeteras_puntos', function (Blueprint $table) {
            $table->id();
            $table->foreignId('usuario_id')->unique()->constrained('usuarios_fidelidad')->cascadeOnDelete();
            $table->bigInteger('saldo_actual')->default(0);
            $table->bigInteger('puntos_acumulados_total')->default(0);
            $table->bigInteger('puntos_canjeados_total')->default(0);
            $table->bigInteger('puntos_expirados_total')->default(0);
            $table->timestamps();
        });

        \Illuminate\Support\Facades\DB::statement(
            'ALTER TABLE billeteras_puntos ADD CONSTRAINT chk_saldo_no_negativo CHECK (saldo_actual >= 0)'
        );
    }

    public function down()
    {
        Schema::dropIfExists('billeteras_puntos');
    }
}
