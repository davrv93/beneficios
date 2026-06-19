<?php

namespace Database\Seeders;

use App\Models\Beneficio;
use App\Models\CategoriaBeneficio;
use App\Models\Marca;
use App\Models\UsuarioFidelidad;
use App\Services\CanjeService;
use App\Services\NivelService;
use App\Services\PuntosService;
use Illuminate\Database\Seeder;

/**
 * Genera transacciones demo usando los SERVICIOS reales (PuntosService,
 * CanjeService) en lugar de insertar filas directamente, para que el
 * saldo de billeteras, el ledger y el stock queden 100% consistentes
 * desde el primer arranque del sistema.
 */
class TransaccionDemoSeeder extends Seeder
{
    public function run()
    {
        $puntosService = app(PuntosService::class);
        $nivelService = app(NivelService::class);
        $canjeService = app(CanjeService::class);

        $jperez = UsuarioFidelidad::where('codigo_upeu', '2021100123')->first();
        $mgarcia = UsuarioFidelidad::where('codigo_upeu', '2020087654')->first();

        $categoriaTec = CategoriaBeneficio::where('slug', 'tecnologia')->first();
        $marcaTech = Marca::where('slug', 'tech-store-peru')->first();

        if ($jperez) {
            // Juan Pérez: varias compras acumulando puntos (queda en nivel Oro por el seeder anterior)
            foreach ([150.00, 89.50, 230.00, 45.00] as $i => $monto) {
                $puntosService->acumularPorCompra(
                    usuario: $jperez, monto: $monto,
                    categoriaId: $categoriaTec?->id, marcaId: $marcaTech?->id,
                    referenciaExterna: "DEMO-JPEREZ-{$i}", origen: 'pos_demo'
                );
            }

            $beneficioCombo = Beneficio::where('nombre', 'LIKE', 'Combo Desayuno%')->first();
            if ($beneficioCombo) {
                try {
                    $canjeService->canjear($jperez, $beneficioCombo);
                } catch (\Throwable $e) {
                    // Si el saldo demo no alcanza, se ignora silenciosamente (no crítico para el seed).
                }
            }
        }

        if ($mgarcia) {
            foreach ([60.00, 120.00] as $i => $monto) {
                $puntosService->acumularPorCompra(
                    usuario: $mgarcia, monto: $monto,
                    referenciaExterna: "DEMO-MGARCIA-{$i}", origen: 'pos_demo'
                );
            }
        }
    }
}
