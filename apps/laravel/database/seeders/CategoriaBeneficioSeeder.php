<?php

namespace Database\Seeders;

use App\Models\CategoriaBeneficio;
use Illuminate\Database\Seeder;

class CategoriaBeneficioSeeder extends Seeder
{
    public function run()
    {
        $categorias = [
            ['nombre' => 'Restaurantes', 'slug' => 'restaurantes', 'icono' => 'utensils', 'orden' => 1],
            ['nombre' => 'Tecnología', 'slug' => 'tecnologia', 'icono' => 'laptop', 'orden' => 2],
            ['nombre' => 'Viajes', 'slug' => 'viajes', 'icono' => 'plane', 'orden' => 3],
            ['nombre' => 'Librería y Útiles', 'slug' => 'libreria-utiles', 'icono' => 'book', 'orden' => 4],
            ['nombre' => 'Salud y Bienestar', 'slug' => 'salud-bienestar', 'icono' => 'heart-pulse', 'orden' => 5],
            ['nombre' => 'Educación Continua', 'slug' => 'educacion-continua', 'icono' => 'graduation-cap', 'orden' => 6],
            ['nombre' => 'Moda y Accesorios', 'slug' => 'moda-accesorios', 'icono' => 'shirt', 'orden' => 7],
            ['nombre' => 'Entretenimiento', 'slug' => 'entretenimiento', 'icono' => 'film', 'orden' => 8],
        ];

        foreach ($categorias as $categoria) {
            CategoriaBeneficio::updateOrCreate(['slug' => $categoria['slug']], $categoria);
        }
    }
}
