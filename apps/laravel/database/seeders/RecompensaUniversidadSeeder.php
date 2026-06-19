<?php

namespace Database\Seeders;

use App\Models\Beneficio;
use App\Models\CategoriaBeneficio;
use App\Models\Marca;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

class RecompensaUniversidadSeeder extends Seeder
{
    public function run()
    {
        $marca = Marca::updateOrCreate(
            ['slug' => 'upeu-recompensas'],
            ['nombre' => 'UPeU Recompensas', 'descripcion' => 'Recompensas administradas directamente por la universidad.', 'activo' => true, 'tipo_proveedor' => 'universidad']
        );

        $catEdu = CategoriaBeneficio::where('slug', 'educacion')->first();
        $catAlim = CategoriaBeneficio::where('slug', 'alimentacion')->first();
        $catTec = CategoriaBeneficio::where('slug', 'tecnologia')->first();

        $items = [
            ['cat' => $catEdu?->id, 'nombre' => 'Merchandising oficial UPeU', 'subtitulo' => 'Polo, tomatodo o cuaderno institucional según stock', 'puntos' => 900, 'tipo' => 'merchandising'],
            ['cat' => $catTec?->id, 'nombre' => '2 horas de internet en laboratorio', 'subtitulo' => 'Crédito interno para laboratorio o biblioteca digital', 'puntos' => 350, 'tipo' => 'internet'],
            ['cat' => $catAlim?->id, 'nombre' => 'Vale comedor universitario', 'subtitulo' => 'Vale parcial para comedor universitario', 'puntos' => 650, 'tipo' => 'comedor'],
            ['cat' => $catEdu?->id, 'nombre' => 'Descuento administrativo en matrícula', 'subtitulo' => 'Cupón sujeto a validación de tesorería y campaña vigente', 'puntos' => 4500, 'tipo' => 'matricula'],
            ['cat' => $catEdu?->id, 'nombre' => 'Descuento simbólico en pensión', 'subtitulo' => 'Beneficio universitario con aprobación de campaña', 'puntos' => 6000, 'tipo' => 'pension'],
        ];

        foreach ($items as $item) {
            Beneficio::updateOrCreate(
                ['slug' => Str::slug($item['nombre'])],
                [
                    'categoria_id' => $item['cat'],
                    'marca_id' => $marca->id,
                    'nombre' => $item['nombre'],
                    'subtitulo' => $item['subtitulo'],
                    'descripcion' => $item['subtitulo'] . '. Recompensa gestionada por la universidad y sujeta a disponibilidad.',
                    'tipo' => 'digital',
                    'modo_canje' => 'puntos',
                    'puntos_requeridos' => $item['puntos'],
                    'precio_efectivo_complemento' => 0,
                    'stock' => 100,
                    'stock_ilimitado' => false,
                    'vigencia_inicio' => now()->subDays(1),
                    'vigencia_fin' => now()->addMonths(6),
                    'activo' => true,
                    'destacado' => in_array($item['tipo'], ['comedor', 'internet'], true),
                    'es_recompensa_universidad' => true,
                    'tipo_recompensa_universidad' => $item['tipo'],
                    'campus' => 'Lima',
                    'prioridad_geo' => 10,
                    'etiquetas' => ['universidad', $item['tipo']],
                    'metadata' => ['fuente' => 'seeder_recompensas_universidad'],
                    'tasa_breakage_estimada' => 8.50,
                ]
            );
        }
    }
}
