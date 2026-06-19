<?php

namespace App\Console\Commands;

use App\Models\BilleteraPuntos;
use App\Services\NotificacionService;
use Illuminate\Console\Command;

class EnviarResumenMensual extends Command
{
    protected $signature = 'fidelidad:resumen-mensual';
    protected $description = 'Envía el estado de cuenta mensual (saldo y movimientos) a todos los usuarios con billetera activa.';

    public function handle(NotificacionService $notificaciones)
    {
        $total = 0;

        BilleteraPuntos::with('usuario')->chunk(200, function ($billeteras) use ($notificaciones, &$total) {
            foreach ($billeteras as $billetera) {
                if (! $billetera->usuario) continue;

                $notificaciones->enviar(
                    $billetera->usuario, 'estado_cuenta_mensual', 'Tu resumen mensual de fidelidad',
                    "Tu saldo actual es de {$billetera->saldo_actual} puntos. Revisa tu billetera para ver el detalle del mes.",
                    ['saldo_actual' => $billetera->saldo_actual],
                    'email'
                );
                $total++;
            }
        });

        $this->info("Resumen mensual enviado a {$total} usuario(s).");
        return self::SUCCESS;
    }
}
