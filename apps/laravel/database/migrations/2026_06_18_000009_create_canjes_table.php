<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateCanjesTable extends Migration
{
    public function up()
    {
        Schema::create('canjes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('usuario_id')->constrained('usuarios_fidelidad');
            $table->foreignId('beneficio_id')->constrained('beneficios');
            $table->string('codigo_canje', 30)->unique();
            $table->enum('modo_canje', ['puntos', 'mixto']);
            $table->unsignedInteger('puntos_utilizados');
            $table->decimal('monto_efectivo_pagado', 10, 2)->default(0);
            $table->string('moneda', 3)->default('PEN');
            $table->string('pasarela_pago_id', 100)->nullable();
            $table->string('pasarela_pago_referencia', 150)->nullable();
            $table->enum('estado', [
                'pendiente_pago', 'confirmado', 'en_preparacion',
                'enviado', 'entregado', 'usado', 'expirado', 'cancelado',
            ])->default('confirmado');
            $table->text('qr_payload')->nullable();
            $table->boolean('requiere_2fa')->default(false);
            $table->timestamp('confirmado_2fa_en')->nullable();
            $table->timestamp('fecha_expiracion_cupon')->nullable();
            $table->timestamp('fecha_uso')->nullable();
            $table->json('metadata')->nullable();
            $table->timestamps();

            $table->index(['usuario_id', 'estado']);
            $table->index(['estado', 'created_at']);
        });
    }

    public function down()
    {
        Schema::dropIfExists('canjes');
    }
}
