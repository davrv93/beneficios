<?php

namespace Database\Seeders;

use App\Models\NivelFidelidad;
use Illuminate\Database\Seeder;

class NivelFidelidadSeeder extends Seeder
{
    public function run()
    {
        $niveles = [
            [
                'nombre' => 'Plata', 'slug' => 'plata', 'orden' => 1, 'puntos_minimos_anuales' => 0,
                'color_hex' => '#B0B0B5', 'icono' => 'medal-silver', 'multiplicador_acumulacion' => 1.00,
                'beneficios_descripcion' => 'Acceso al catálogo base de beneficios UPeU y notificaciones de promociones.',
            ],
            [
                'nombre' => 'Oro', 'slug' => 'oro', 'orden' => 2, 'puntos_minimos_anuales' => 3000,
                'color_hex' => '#D4AF37', 'icono' => 'medal-gold', 'multiplicador_acumulacion' => 1.25,
                'beneficios_descripcion' => '25% más de puntos por compra, acceso anticipado a promociones y soporte prioritario.',
            ],
            [
                'nombre' => 'Platino', 'slug' => 'platino', 'orden' => 3, 'puntos_minimos_anuales' => 8000,
                'color_hex' => '#8E9AAF', 'icono' => 'medal-platinum', 'multiplicador_acumulacion' => 1.50,
                'beneficios_descripcion' => '50% más de puntos por compra, beneficios exclusivos Platino y línea directa con Bienestar Universitario.',
            ],
        ];

        foreach ($niveles as $nivel) {
            NivelFidelidad::updateOrCreate(['slug' => $nivel['slug']], $nivel);
        }
    }
}
