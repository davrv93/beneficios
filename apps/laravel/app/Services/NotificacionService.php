<?php

namespace App\Services;

use App\Models\AlertaFraude;
use App\Models\NotificacionEnviada;
use App\Models\UsuarioFidelidad;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

/**
 * Pasarela de notificaciones omnicanal: registra la notificación
 * in-app (BD), y emite el evento en tiempo real al servicio Socket.IO
 * para que llegue inmediatamente al cliente conectado. El envío real
 * de push (FCM/APNs) y correo se delega a este servicio para tener
 * un único punto de integración.
 */
class NotificacionService
{
    public function enviar(UsuarioFidelidad $usuario, string $tipo, string $titulo, string $cuerpo, array $datos = [], string $canal = 'in_app'): void
    {
        $notificacion = \App\Models\NotificacionEnviada::create([
            'usuario_id' => $usuario->id,
            'canal' => $canal,
            'tipo' => $tipo,
            'titulo' => $titulo,
            'cuerpo' => $cuerpo,
            'datos_adicionales' => $datos,
            'enviada_en' => now(),
        ]);

        $this->emitirAlSocket($usuario->id, 'notificacion:nueva', [
            'id' => $notificacion->id,
            'tipo' => $tipo,
            'titulo' => $titulo,
            'cuerpo' => $cuerpo,
            'datos' => $datos,
        ]);
    }

    public function notificarBeneficioCercano(UsuarioFidelidad $usuario, string $nombreTienda, int $beneficioId): void
    {
        $this->enviar(
            $usuario, 'beneficio_cercano', '¡Tienes un beneficio cerca!',
            "Estás cerca de {$nombreTienda}. Revisa los beneficios disponibles para canjear.",
            ['beneficio_id' => $beneficioId, 'tienda' => $nombreTienda]
        );
    }

    public function notificarCanjeConfirmado(UsuarioFidelidad $usuario, string $nombreBeneficio, string $codigoCanje): void
    {
        $this->enviar(
            $usuario, 'canje_confirmado', 'Canje confirmado',
            "Tu canje de '{$nombreBeneficio}' fue confirmado. Código: {$codigoCanje}",
            ['codigo_canje' => $codigoCanje]
        );
    }

    public function notificarNivelAlcanzado(UsuarioFidelidad $usuario, string $nombreNivel): void
    {
        $this->enviar(
            $usuario, 'nivel_alcanzado', '¡Subiste de nivel!',
            "Felicidades, alcanzaste el nivel {$nombreNivel}. Revisa tus nuevos beneficios exclusivos.",
            ['nivel' => $nombreNivel]
        );
    }

    public function notificarMisionCompletada(UsuarioFidelidad $usuario, string $nombreMision, int $puntosGanados): void
    {
        $this->enviar(
            $usuario, 'mision_completada', '¡Misión completada!',
            "Completaste '{$nombreMision}' y ganaste {$puntosGanados} puntos extra.",
            ['puntos' => $puntosGanados]
        );
    }

    public function notificarAdminsAlertaFraude(AlertaFraude $alerta): void
    {
        $this->emitirAlSocket(null, 'admin:alerta_fraude', [
            'id' => $alerta->id,
            'tipo' => $alerta->tipo,
            'severidad' => $alerta->severidad,
            'descripcion' => $alerta->descripcion,
            'usuario_id' => $alerta->usuario_id,
        ], canalSala: 'admins');
    }

    /**
     * Envía un evento al servicio Node/Socket.IO vía su API HTTP interna
     * (autenticada con SOCKET_EMIT_TOKEN), que se encarga de hacer el
     * `io.to(room).emit(...)` real. Esto desacopla Laravel de mantener
     * conexiones websocket persistentes.
     */
    protected function emitirAlSocket(?int $usuarioId, string $evento, array $payload, string $canalSala = 'usuario'): void
    {
        try {
            $url = rtrim(config('services.socket.internal_url'), '/') . '/internal/emit';
            Http::withToken(config('services.socket.emit_token'))
                ->timeout(3)
                ->post($url, [
                    'room' => $canalSala === 'admins' ? 'admins' : "usuario:{$usuarioId}",
                    'event' => $evento,
                    'payload' => $payload,
                ]);
        } catch (\Throwable $e) {
            Log::warning('No se pudo emitir evento al socket (el polling de fallback lo cubrirá)', [
                'evento' => $evento, 'error' => $e->getMessage(),
            ]);
        }
    }
}
