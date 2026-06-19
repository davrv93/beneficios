<?php

namespace Database\Seeders;

use App\Models\SegmentoUsuario;
use Illuminate\Database\Seeder;

class SegmentoUsuarioSeeder extends Seeder
{
    public function run()
    {
        $segmentos = [
            [
                'nombre' => 'Usuarios Inactivos 60 días', 'slug' => 'usuarios-inactivos-60-dias',
                'descripcion' => 'Estudiantes y egresados sin actividad reciente, para campañas de reactivación.',
                'criterio_json' => ['inactividad_dias' => 60], 'es_dinamico' => true,
            ],
            [
                'nombre' => 'Estudiantes Sede Lima', 'slug' => 'estudiantes-sede-lima',
                'descripcion' => 'Estudiantes activos en la sede Lima, para promociones del campus Ñaña.',
                'criterio_json' => ['tipo_usuario' => 'estudiante', 'sede' => 'Lima'], 'es_dinamico' => true,
            ],
            [
                'nombre' => 'Egresados', 'slug' => 'egresados',
                'descripcion' => 'Segmento de egresados UPeU para beneficios de educación continua.',
                'criterio_json' => ['tipo_usuario' => 'egresado'], 'es_dinamico' => true,
            ],
        ];

        foreach ($segmentos as $segmento) {
            $segmento['activo'] = true;
            SegmentoUsuario::updateOrCreate(['slug' => $segmento['slug']], $segmento);
        }
    }
}
