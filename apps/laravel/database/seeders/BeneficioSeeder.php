<?php

namespace Database\Seeders;

use App\Models\Beneficio;
use App\Models\CategoriaBeneficio;
use App\Models\Marca;
use App\Models\NivelFidelidad;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

class BeneficioSeeder extends Seeder
{
    public function run()
    {
        $cat = fn (string $slug) => CategoriaBeneficio::where('slug', $slug)->first()?->id;
        $marca = fn (string $slug) => Marca::where('slug', $slug)->first()?->id;
        $nivel = fn (string $slug) => NivelFidelidad::where('slug', $slug)->first()?->id;

        $beneficios = [
            [
                'categoria_id' => $cat('restaurantes'), 'marca_id' => $marca('cafeteria-upeu-central'),
                'nombre' => 'Combo Desayuno Saludable NEWSTART', 'descripcion' => 'Combo de desayuno basado en los principios NEWSTART: jugo natural, pan integral y fruta de estación.',
                'tipo' => 'digital', 'modo_canje' => 'puntos', 'puntos_requeridos' => 300,
                'stock' => 200, 'stock_ilimitado' => false, 'destacado' => true,
            ],
            [
                'categoria_id' => $cat('libreria-utiles'), 'marca_id' => $marca('libreria-upeu'),
                'nombre' => 'Vale S/30 en Librería UPeU', 'descripcion' => 'Vale de consumo para útiles, libros y material académico en la Librería UPeU.',
                'tipo' => 'digital', 'modo_canje' => 'puntos', 'puntos_requeridos' => 800,
                'stock' => 100, 'stock_ilimitado' => false,
            ],
            [
                'categoria_id' => $cat('libreria-utiles'), 'marca_id' => $marca('editorial-imprenta-union'),
                'nombre' => 'Libro "El Camino a Cristo" - Edición especial', 'descripcion' => 'Edición especial de Editorial Imprenta Unión, libro clásico adventista.',
                'tipo' => 'digital', 'modo_canje' => 'puntos', 'puntos_requeridos' => 450,
                'stock' => 150, 'stock_ilimitado' => false,
            ],
            [
                'categoria_id' => $cat('salud-bienestar'), 'marca_id' => $marca('centro-medico-upeu'),
                'nombre' => 'Chequeo de Bienestar NEWSTART', 'descripcion' => 'Evaluación integral de bienestar (nutrición, ejercicio, descanso) en el Centro Médico UPeU.',
                'tipo' => 'digital', 'modo_canje' => 'puntos', 'puntos_requeridos' => 1200,
                'stock' => 50, 'stock_ilimitado' => false, 'destacado' => true,
            ],
            [
                'categoria_id' => $cat('salud-bienestar'), 'marca_id' => $marca('newstart-wellness-center'),
                'nombre' => 'Sesión de Masoterapia NEWSTART', 'descripcion' => 'Sesión de 45 minutos en el centro de bienestar NEWSTART.',
                'tipo' => 'digital', 'modo_canje' => 'mixto', 'puntos_requeridos' => 1000,
                'precio_efectivo_complemento' => 25.00, 'stock' => 30, 'stock_ilimitado' => false,
            ],
            [
                'categoria_id' => $cat('tecnologia'), 'marca_id' => $marca('tech-store-peru'),
                'nombre' => 'Audífonos Inalámbricos Bluetooth', 'descripcion' => 'Audífonos inalámbricos con cancelación de ruido, ideales para clases virtuales.',
                'tipo' => 'fisico', 'modo_canje' => 'mixto', 'puntos_requeridos' => 4000,
                'precio_efectivo_complemento' => 49.90, 'stock' => 20, 'stock_ilimitado' => false,
                'nivel_minimo_requerido' => $nivel('oro'), 'destacado' => true,
            ],
            [
                'categoria_id' => $cat('tecnologia'), 'marca_id' => $marca('tech-store-peru'),
                'nombre' => 'Power Bank 10000mAh', 'descripcion' => 'Batería portátil de alta capacidad.',
                'tipo' => 'fisico', 'modo_canje' => 'puntos', 'puntos_requeridos' => 3500,
                'stock' => 25, 'stock_ilimitado' => false,
            ],
            [
                'categoria_id' => $cat('viajes'), 'marca_id' => $marca('viajes-adventistas-peru'),
                'nombre' => 'Descuento S/100 Gira Misionera', 'descripcion' => 'Descuento aplicable a giras misioneras organizadas por Viajes Adventistas Perú.',
                'tipo' => 'digital', 'modo_canje' => 'puntos', 'puntos_requeridos' => 2500,
                'stock' => 0, 'stock_ilimitado' => true,
            ],
            [
                'categoria_id' => $cat('entretenimiento'), 'marca_id' => $marca('cineplanet'),
                'nombre' => '2x1 en Entradas Cineplanet', 'descripcion' => 'Promoción 2x1 válida de lunes a jueves.',
                'tipo' => 'digital', 'modo_canje' => 'puntos', 'puntos_requeridos' => 600,
                'stock' => 80, 'stock_ilimitado' => false,
            ],
            [
                'categoria_id' => $cat('educacion-continua'), 'marca_id' => $marca('editorial-imprenta-union'),
                'nombre' => 'Beca parcial Diplomado Liderazgo Cristiano', 'descripcion' => 'Beca del 30% en el Diplomado de Liderazgo Cristiano de Educación Continua UPeU.',
                'tipo' => 'digital', 'modo_canje' => 'puntos', 'puntos_requeridos' => 6000,
                'stock' => 15, 'stock_ilimitado' => false, 'nivel_minimo_requerido' => $nivel('platino'), 'destacado' => true,
            ],
        ];

        foreach ($beneficios as $b) {
            $b['slug'] = Str::slug($b['nombre']) . '-' . Str::random(5);
            $b['precio_efectivo_complemento'] = $b['precio_efectivo_complemento'] ?? 0;
            $b['vigencia_inicio'] = now()->subDays(10);
            $b['vigencia_fin'] = now()->addMonths(6);
            $b['activo'] = true;
            $b['destacado'] = $b['destacado'] ?? false;
            $b['tasa_breakage_estimada'] = 12.50;

            Beneficio::create($b);
        }
    }
}
