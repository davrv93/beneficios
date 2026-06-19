<?php

namespace Database\Seeders;

use App\Models\Beneficio;
use App\Models\VoucherDigital;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

class VoucherDigitalSeeder extends Seeder
{
    public function run()
    {
        $beneficiosDigitales = Beneficio::where('tipo', 'digital')->get();

        foreach ($beneficiosDigitales as $beneficio) {
            $cantidad = min($beneficio->stock, 30);

            for ($i = 0; $i < $cantidad; $i++) {
                VoucherDigital::create([
                    'beneficio_id' => $beneficio->id,
                    'codigo' => strtoupper(Str::random(4)) . '-' . strtoupper(Str::random(4)),
                    'tipo_codigo' => 'qr',
                    'estado' => VoucherDigital::ESTADO_DISPONIBLE,
                    'fecha_expiracion' => now()->addMonths(6),
                ]);
            }
        }
    }
}
