<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateTransaccionesPosTable extends Migration
{
    public function up()
    {
        Schema::create('transacciones_pos', function (Blueprint $table) {
            $table->id();
            $table->string('usuario_codigo_upeu', 20)->index();
            $table->foreignId('usuario_id')->nullable()->constrained('usuarios_fidelidad')->nullOnDelete();
            $table->string('sistema_origen', 50)->comment('POS, ERP, CRM, etc');
            $table->string('referencia_externa', 100)->unique()
                ->comment('ID de transacción del sistema externo, para idempotencia');
            $table->decimal('monto', 12, 2);
            $table->string('moneda', 3)->default('PEN');
            $table->foreignId('categoria_id')->nullable()->constrained('categorias_beneficio')->nullOnDelete();
            $table->foreignId('marca_id')->nullable()->constrained('marcas')->nullOnDelete();
            $table->foreignId('tienda_fisica_id')->nullable()->constrained('tiendas_fisicas')->nullOnDelete();
            $table->enum('estado', ['recibido', 'procesado', 'rechazado', 'en_revision_fraude'])->default('recibido');
            $table->unsignedInteger('puntos_otorgados')->default(0);
            $table->json('payload_original')->nullable();
            $table->timestamp('procesado_en')->nullable();
            $table->timestamps();

            $table->index(['estado', 'created_at']);
        });
    }

    public function down()
    {
        Schema::dropIfExists('transacciones_pos');
    }
}
