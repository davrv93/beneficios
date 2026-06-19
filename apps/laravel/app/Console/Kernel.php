<?php

namespace App\Console;

use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Foundation\Console\Kernel as ConsoleKernel;

class Kernel extends ConsoleKernel
{
    protected $commands = [
        \App\Console\Commands\ExpirarPuntosVencidos::class,
        \App\Console\Commands\NotificarPuntosPorVencer::class,
        \App\Console\Commands\EnviarResumenMensual::class,
        \App\Console\Commands\DetectarSegmentosInactivos::class,
    ];

    protected function schedule(Schedule $schedule)
    {
        // Expira lotes de puntos vencidos todos los días a las 02:00 (hora baja de tráfico).
        $schedule->command('fidelidad:expirar-puntos')->dailyAt('02:00')->withoutOverlapping();

        // Notifica puntos próximos a vencer (30, 7 y 1 día antes) todos los días a las 08:00.
        $schedule->command('fidelidad:notificar-por-vencer')->dailyAt('08:00')->withoutOverlapping();

        // Estado de cuenta mensual, el día 1 de cada mes a las 09:00.
        $schedule->command('fidelidad:resumen-mensual')->monthlyOn(1, '09:00');

        // Recalcula segmentos dinámicos (ej. usuarios inactivos) cada noche.
        $schedule->command('fidelidad:detectar-inactivos')->dailyAt('03:00')->withoutOverlapping();
    }

    protected function commands()
    {
        $this->load(__DIR__ . '/Commands');
        require base_path('routes/console.php');
    }
}
