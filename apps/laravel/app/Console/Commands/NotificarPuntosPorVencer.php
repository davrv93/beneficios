<?php

namespace App\Console\Commands;

use App\Models\TransaccionPuntos;
use App\Services\NotificacionService;
use Illuminate\Console\Command;

class NotificarPuntosPorVencer extends Command
{
    protected $signature = 'fidelidad:notificar-por-vencer';
    protected $description = 'Envía alertas a usuarios con puntos próximos a vencer (30, 7 y 1 día antes).';

    public function handle(NotificacionService $notificaciones)
    {
        $diasAlerta = config('fidelidad.alerta_expiracion_dias', [30, 7, 1]);
        $totalNotificados = 0;

        foreach ($diasAlerta as $dias) {
            $lotes = TransaccionPuntos::with('usuario')
                ->where('tipo', TransaccionPuntos::TIPO_ACUMULACION)
                ->where('puntos_restantes', '>', 0)
                ->whereDate('fecha_expiracion', now()->addDays($dias)->toDateString())
                ->get()
                ->groupBy('usuario_id');

            foreach ($lotes as $usuarioId => $lotesUsuario) {
                $usuario = $lotesUsuario->first()->usuario;
                if (! $usuario) continue;

                $totalPuntos = $lotesUsuario->sum('puntos_restantes');

                $notificaciones->enviar(
                    $usuario, 'expiracion_puntos', 'Tus puntos están por vencer',
                    "Tienes {$totalPuntos} puntos que vencen en {$dias} día(s). ¡Cánjealos antes de que expiren!",
                    ['puntos' => $totalPuntos, 'dias_restantes' => $dias]
                );

                $totalNotificados++;
            }
        }

        $this->info("Notificaciones de expiración enviadas a {$totalNotificados} usuario(s).");
        return self::SUCCESS;
    }
}
