<?php

namespace Database\Seeders;

use App\Models\Marca;
use Illuminate\Database\Seeder;

class MarcaSeeder extends Seeder
{
    public function run()
    {
        $marcas = [
            ['nombre' => 'Cafetería UPeU Central', 'slug' => 'cafeteria-upeu-central', 'descripcion' => 'Cafetería del campus principal de la Universidad Peruana Unión.'],
            ['nombre' => 'Librería UPeU', 'slug' => 'libreria-upeu', 'descripcion' => 'Librería institucional con material académico y útiles.'],
            ['nombre' => 'Editorial Imprenta Unión', 'slug' => 'editorial-imprenta-union', 'descripcion' => 'Editorial adventista, libros y materiales NEWSTART.'],
            ['nombre' => 'Centro Médico UPeU', 'slug' => 'centro-medico-upeu', 'descripcion' => 'Servicios de salud y bienestar estudiantil del campus.'],
            ['nombre' => 'Tech Store Peru', 'slug' => 'tech-store-peru', 'descripcion' => 'Tienda de tecnología y electrónica, partner externo.'],
            ['nombre' => 'Viajes Adventistas Perú', 'slug' => 'viajes-adventistas-peru', 'descripcion' => 'Agencia de viajes especializada en giras misioneras y turismo familiar.'],
            ['nombre' => 'NEWSTART Wellness Center', 'slug' => 'newstart-wellness-center', 'descripcion' => 'Centro de bienestar basado en el modelo NEWSTART adventista.'],
            ['nombre' => 'Cineplanet', 'slug' => 'cineplanet', 'descripcion' => 'Cadena de cines, partner externo de entretenimiento.'],
        ];

        foreach ($marcas as $marca) {
            Marca::updateOrCreate(['slug' => $marca['slug']], $marca);
        }
    }
}
