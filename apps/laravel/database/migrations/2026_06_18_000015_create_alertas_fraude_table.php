<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

class CreateAlertasFraudeTable extends Migration
{
    public function up()
    {
        Schema::create('alertas_fraude', function (Blueprint $table) {
            $table->id();
            $table->foreignId('usuario_id')->constrained('usuarios_fidelidad')->cascadeOnDelete();
            $table->enum('tipo', [
                'acumulacion_masiva_ventana_corta', 'canje_alto_valor_sin_2fa',
                'multiples_dispositivos_sospechosos', 'velocidad_geografica_imposible',
            ]);
            $table->enum('severidad', ['baja', 'media', 'alta', 'critica'])->default('media');
            $table->enum('estado', ['abierta', 'revisada_falso_positivo', 'confirmada', 'cuenta_bloqueada'])->default('abierta');
            $table->text('descripcion')->nullable();
            $table->json('datos_contexto')->nullable();
            $table->foreignId('revisada_por_admin_id')->nullable()->constrained('usuarios_fidelidad')->nullOnDelete();
            $table->timestamp('revisada_en')->nullable();
            $table->timestamps();

            $table->index(['estado', 'severidad']);
            $table->index(['usuario_id', 'created_at']);
        });
    }

    public function down()
    {
        Schema::dropIfExists('alertas_fraude');
    }
}
