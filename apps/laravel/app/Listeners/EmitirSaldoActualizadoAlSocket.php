<?php

namespace App\Listeners;

use App\Events\SaldoPuntosActualizado;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Emite el evento 'wallet:saldo_actualizado' al servicio Socket.IO
 * para que la app (web/móvil) actualice la billetera de puntos en
 * tiempo real sin necesidad de hacer polling. Si el socket no
 * responde, el cliente igual lo verá vía su polling de respaldo.
 */
class EmitirSaldoActualizadoAlSocket
{
    public function handle(SaldoPuntosActualizado $event): void
    {
        try {
            $url = rtrim(config('services.socket.internal_url'), '/') . '/internal/emit';
            Http::withToken(config('services.socket.emit_token'))
                ->timeout(3)
                ->post($url, [
                    'room' => "usuario:{$event->usuario->id}",
                    'event' => 'wallet:saldo_actualizado',
                    'payload' => [
                        'saldo_actual' => $event->nuevoSaldo,
                        'tipo_movimiento' => $event->tipoMovimiento,
                        'delta' => $event->delta,
                        'timestamp' => now()->toIso8601String(),
                    ],
                ]);
        } catch (\Throwable $e) {
            Log::warning('No se pudo emitir saldo actualizado al socket', ['error' => $e->getMessage()]);
        }
    }
}
