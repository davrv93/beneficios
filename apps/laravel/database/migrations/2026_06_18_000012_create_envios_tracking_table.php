<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateEnviosTrackingTable extends Migration
{
    public function up()
    {
        Schema::create('envios_tracking', function (Blueprint $table) {
            $table->id();
            $table->foreignId('canje_id')->unique()->constrained('canjes')->cascadeOnDelete();
            $table->string('transportista', 100)->nullable();
            $table->string('numero_guia', 100)->nullable();
            $table->enum('estado_actual', [
                'registrado', 'en_almacen', 'despachado', 'en_ruta', 'entregado', 'fallido',
            ])->default('registrado');
            $table->text('direccion_entrega')->nullable();
            $table->date('fecha_estimada_entrega')->nullable();
            $table->timestamp('fecha_entrega_real')->nullable();
            $table->timestamps();
        });

        Schema::create('envio_tracking_eventos', function (Blueprint $table) {
            $table->id();
            $table->foreignId('envio_id')->constrained('envios_tracking')->cascadeOnDelete();
            $table->string('estado', 50);
            $table->string('descripcion', 255)->nullable();
            $table->string('ubicacion', 150)->nullable();
            $table->timestamp('ocurrido_en');
        });
    }

    public function down()
    {
        Schema::dropIfExists('envio_tracking_eventos');
        Schema::dropIfExists('envios_tracking');
    }
}
