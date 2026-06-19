<?php

namespace App\Console\Commands;

use App\Services\PuntosService;
use Illuminate\Console\Command;

class ExpirarPuntosVencidos extends Command
{
    protected $signature = 'fidelidad:expirar-puntos';
    protected $description = 'Expira los lotes de puntos cuya fecha de expiración ya pasó y actualiza el saldo de las billeteras.';

    public function handle(PuntosService $puntos)
    {
        $this->info('Iniciando expiración de puntos vencidos...');
        $total = $puntos->expirarLotesVencidos();
        $this->info("Listo. Total de puntos expirados: {$total}");
        return self::SUCCESS;
    }
}
