<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateDispositivosNotificacionesTable extends Migration
{
    public function up()
    {
        Schema::create('dispositivos_push', function (Blueprint $table) {
            $table->id();
            $table->foreignId('usuario_id')->constrained('usuarios_fidelidad')->cascadeOnDelete();
            $table->string('push_token', 255);
            $table->enum('plataforma', ['android', 'ios', 'web']);
            $table->boolean('activo')->default(true);
            $table->timestamp('ultimo_uso')->nullable();
            $table->timestamps();

            $table->unique(['usuario_id', 'push_token']);
        });

        Schema::create('notificaciones_enviadas', function (Blueprint $table) {
            $table->id();
            $table->foreignId('usuario_id')->constrained('usuarios_fidelidad')->cascadeOnDelete();
            $table->enum('canal', ['push', 'email', 'in_app']);
            $table->enum('tipo', [
                'expiracion_puntos', 'beneficio_cercano', 'estado_cuenta_mensual',
                'canje_confirmado', 'envio_actualizado', 'mision_completada', 'nivel_alcanzado', 'alerta_fraude',
            ]);
            $table->string('titulo', 200);
            $table->text('cuerpo');
            $table->json('datos_adicionales')->nullable();
            $table->boolean('leida')->default(false);
            $table->timestamp('enviada_en')->nullable();
            $table->timestamps();

            $table->index(['usuario_id', 'leida']);
        });
    }

    public function down()
    {
        Schema::dropIfExists('notificaciones_enviadas');
        Schema::dropIfExists('dispositivos_push');
    }
}
