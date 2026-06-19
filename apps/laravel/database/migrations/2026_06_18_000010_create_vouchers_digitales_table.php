<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateVouchersDigitalesTable extends Migration
{
    public function up()
    {
        Schema::create('vouchers_digitales', function (Blueprint $table) {
            $table->id();
            $table->foreignId('beneficio_id')->constrained('beneficios')->cascadeOnDelete();
            $table->string('codigo', 100)->comment('Código de cupón, QR payload o código de barras');
            $table->enum('tipo_codigo', ['qr', 'codigo_barras', 'alfanumerico'])->default('alfanumerico');
            $table->enum('estado', ['disponible', 'asignado', 'usado', 'expirado'])->default('disponible');
            $table->foreignId('canje_id')->nullable()->constrained('canjes')->nullOnDelete();
            $table->timestamp('fecha_expiracion')->nullable();
            $table->timestamp('fecha_uso')->nullable();
            $table->timestamps();

            $table->unique(['beneficio_id', 'codigo']);
            $table->index(['beneficio_id', 'estado']);
        });
    }

    public function down()
    {
        Schema::dropIfExists('vouchers_digitales');
    }
}
