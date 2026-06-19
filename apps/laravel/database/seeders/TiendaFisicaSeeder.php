<?php

namespace Database\Seeders;

use App\Models\Marca;
use App\Models\TiendaFisica;
use Illuminate\Database\Seeder;

class TiendaFisicaSeeder extends Seeder
{
    public function run()
    {
        $cafeteria = Marca::where('slug', 'cafeteria-upeu-central')->first();
        $libreria = Marca::where('slug', 'libreria-upeu')->first();
        $centroMedico = Marca::where('slug', 'centro-medico-upeu')->first();
        $techStore = Marca::where('slug', 'tech-store-peru')->first();

        $tiendas = [
            // Campus UPeU Ñaña, Lima (coordenadas reales aproximadas del campus)
            ['marca_id' => $cafeteria?->id, 'nombre' => 'Cafetería Campus Ñaña', 'direccion' => 'Km 19 Carretera Central, Ñaña, Lurigancho, Lima', 'latitud' => -11.9783, 'longitud' => -76.8456],
            ['marca_id' => $libreria?->id, 'nombre' => 'Librería UPeU - Campus Ñaña', 'direccion' => 'Km 19 Carretera Central, Ñaña, Lurigancho, Lima', 'latitud' => -11.9779, 'longitud' => -76.8461],
            ['marca_id' => $centroMedico?->id, 'nombre' => 'Centro Médico Campus Ñaña', 'direccion' => 'Km 19 Carretera Central, Ñaña, Lurigancho, Lima', 'latitud' => -11.9788, 'longitud' => -76.8449],
            // Filial Juliaca
            ['marca_id' => $cafeteria?->id, 'nombre' => 'Cafetería Filial Juliaca', 'direccion' => 'Av. Independencia, Juliaca, Puno', 'latitud' => -15.4997, 'longitud' => -70.1336],
            // Tienda partner externo cerca del campus
            ['marca_id' => $techStore?->id, 'nombre' => 'Tech Store - Chosica', 'direccion' => 'Av. Nicolás Ayllón, Chosica, Lima', 'latitud' => -11.9341, 'longitud' => -76.7037],
        ];

        foreach ($tiendas as $tienda) {
            if (! $tienda['marca_id']) continue;
            TiendaFisica::updateOrCreate(
                ['nombre' => $tienda['nombre']],
                $tienda + ['radio_notificacion_metros' => 250, 'activo' => true]
            );
        }
    }
}
