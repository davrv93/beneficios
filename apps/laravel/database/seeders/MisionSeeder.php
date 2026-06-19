<?php

namespace Database\Seeders;

use App\Models\CategoriaBeneficio;
use App\Models\Mision;
use Illuminate\Database\Seeder;

class MisionSeeder extends Seeder
{
    public function run()
    {
        $misiones = [
            [
                'nombre' => 'Completa 3 compras este mes',
                'descripcion' => 'Realiza 3 compras en cualquier marca afiliada durante el mes y gana puntos extra.',
                'tipo' => Mision::TIPO_COMPRAS_COUNT, 'meta_valor' => 3, 'puntos_recompensa' => 500,
                'periodo_inicio' => now()->startOfMonth(), 'periodo_fin' => now()->endOfMonth(),
            ],
            [
                'nombre' => 'Acumula 1000 puntos en el semestre',
                'descripcion' => 'Suma 1000 puntos por tus compras en lo que va del semestre académico.',
                'tipo' => Mision::TIPO_PUNTOS_ACUMULADOS, 'meta_valor' => 1000, 'puntos_recompensa' => 200,
                'periodo_inicio' => now()->startOfYear(), 'periodo_fin' => now()->endOfYear(),
            ],
            [
                'nombre' => 'Tu primer canje',
                'descripcion' => 'Realiza tu primer canje de beneficios y desbloquea una recompensa de bienvenida.',
                'tipo' => Mision::TIPO_CANJES_COUNT, 'meta_valor' => 1, 'puntos_recompensa' => 150,
                'periodo_inicio' => null, 'periodo_fin' => null,
            ],
            [
                'nombre' => 'Cuida tu bienestar: 2 compras en Salud',
                'descripcion' => 'Realiza 2 compras en la categoría Salud y Bienestar (NEWSTART) este mes.',
                'tipo' => Mision::TIPO_CATEGORIA_ESPECIFICA, 'meta_valor' => 2, 'puntos_recompensa' => 350,
                'categoria_objetivo_id' => CategoriaBeneficio::where('slug', 'salud-bienestar')->first()?->id,
                'periodo_inicio' => now()->startOfMonth(), 'periodo_fin' => now()->endOfMonth(),
            ],
        ];

        foreach ($misiones as $mision) {
            $mision['activo'] = true;
            Mision::updateOrCreate(['nombre' => $mision['nombre']], $mision);
        }
    }
}
