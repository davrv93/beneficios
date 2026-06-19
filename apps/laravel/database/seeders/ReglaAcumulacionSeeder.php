<?php

namespace Database\Seeders;

use App\Models\CategoriaBeneficio;
use App\Models\ReglaAcumulacion;
use Illuminate\Database\Seeder;

class ReglaAcumulacionSeeder extends Seeder
{
    public function run()
    {
        // Regla base: 1 punto por cada S/ 1 gastado, aplica a todo.
        ReglaAcumulacion::updateOrCreate(
            ['nombre' => 'Regla base UPeU'],
            [
                'ratio_puntos_por_moneda' => 1.0000,
                'multiplicador' => 1.00,
                'categoria_id' => null,
                'marca_id' => null,
                'prioridad' => 0,
                'activo' => true,
            ]
        );

        $tecnologia = CategoriaBeneficio::where('slug', 'tecnologia')->first();
        $salud = CategoriaBeneficio::where('slug', 'salud-bienestar')->first();

        if ($tecnologia) {
            ReglaAcumulacion::updateOrCreate(
                ['nombre' => 'Campaña x2 Tecnología fin de semana'],
                [
                    'ratio_puntos_por_moneda' => 1.0000,
                    'multiplicador' => 2.00,
                    'categoria_id' => $tecnologia->id,
                    'dias_semana_aplicable' => ['saturday', 'sunday'],
                    'prioridad' => 10,
                    'activo' => true,
                ]
            );
        }

        if ($salud) {
            ReglaAcumulacion::updateOrCreate(
                ['nombre' => 'Bono Bienestar NEWSTART'],
                [
                    'ratio_puntos_por_moneda' => 1.5000,
                    'multiplicador' => 1.00,
                    'categoria_id' => $salud->id,
                    'prioridad' => 5,
                    'activo' => true,
                ]
            );
        }
    }
}
