<?php

namespace App\Listeners;

use App\Events\CanjeRealizado;
use App\Services\MisionService;
use App\Services\NotificacionService;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class ProcesarCanjeRealizado
{
    public function __construct(
        protected NotificacionService $notificaciones,
        protected MisionService $misiones,
    ) {
    }

    public function handle(CanjeRealizado $event): void
    {
        $canje = $event->canje;

        $this->notificaciones->notificarCanjeConfirmado(
            $canje->usuario, $canje->beneficio->nombre, $canje->codigo_canje
        );

        $this->misiones->registrarEvento($canje->usuario, 'canjes_count');

        $this->emitirAlSocket($canje);
    }

    protected function emitirAlSocket($canje): void
    {
        try {
            $url = rtrim(config('services.socket.internal_url'), '/') . '/internal/emit';
            Http::withToken(config('services.socket.emit_token'))
                ->timeout(3)
                ->post($url, [
                    'room' => "usuario:{$canje->usuario_id}",
                    'event' => 'canje:confirmado',
                    'payload' => [
                        'codigo_canje' => $canje->codigo_canje,
                        'beneficio' => $canje->beneficio->nombre,
                        'estado' => $canje->estado,
                    ],
                ]);
        } catch (\Throwable $e) {
            Log::warning('No se pudo emitir canje realizado al socket', ['error' => $e->getMessage()]);
        }
    }
}
