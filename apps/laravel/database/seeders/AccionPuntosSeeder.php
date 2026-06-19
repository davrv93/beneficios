<?php

namespace Database\Seeders;

use App\Models\AccionPuntos;
use Illuminate\Database\Seeder;

class AccionPuntosSeeder extends Seeder
{
    public function run()
    {
        $acciones = [
            ['codigo' => 'checkin_diario', 'nombre' => 'Check-in diario', 'descripcion' => 'Entrar a la app cada día. Al quinto día seguido recibe multiplicador.', 'tipo_esfuerzo' => 'app', 'puntos_base' => 10, 'frecuencia_limite' => 'daily', 'max_por_periodo' => 1],
            ['codigo' => 'feedback_comercio', 'nombre' => 'Feedback del comercio', 'descripcion' => 'Calificar y dejar reseña breve de un beneficio usado.', 'tipo_esfuerzo' => 'app', 'puntos_base' => 20, 'frecuencia_limite' => 'none', 'max_por_periodo' => 100],
            ['codigo' => 'perfil_completo', 'nombre' => 'Perfil completo', 'descripcion' => 'Completar datos opcionales para personalización.', 'tipo_esfuerzo' => 'app', 'puntos_base' => 80, 'frecuencia_limite' => 'once', 'max_por_periodo' => 1],
            ['codigo' => 'asistencia_evento_qr', 'nombre' => 'Asistencia a evento UPeU', 'descripcion' => 'Escanear QR de ponencia, congreso, feria o actividad cultural.', 'tipo_esfuerzo' => 'institucional', 'puntos_base' => 50, 'frecuencia_limite' => 'none', 'max_por_periodo' => 100],
            ['codigo' => 'biblioteca_puntual', 'nombre' => 'Biblioteca puntual', 'descripcion' => 'Devolver libros a tiempo o registrar asistencia temprana.', 'tipo_esfuerzo' => 'academico', 'puntos_base' => 35, 'frecuencia_limite' => 'weekly', 'max_por_periodo' => 3],
            ['codigo' => 'voluntariado_hora', 'nombre' => 'Voluntariado comunitario', 'descripcion' => 'Cada hora validada de voluntariado suma puntos.', 'tipo_esfuerzo' => 'institucional', 'puntos_base' => 60, 'frecuencia_limite' => 'semester', 'max_por_periodo' => 120, 'requiere_validacion' => true],
            ['codigo' => 'reto_pasos', 'nombre' => 'Reto de bienestar: pasos', 'descripcion' => 'Puntos por caminar durante la semana. Promueve salud y estilo de vida activo.', 'tipo_esfuerzo' => 'bienestar', 'puntos_base' => 8, 'frecuencia_limite' => 'weekly', 'max_por_periodo' => 1],
            ['codigo' => 'reciclaje_qr', 'nombre' => 'Campus verde: reciclaje', 'descripcion' => 'Escanear QR en estaciones de reciclaje luego de depositar botellas o papel.', 'tipo_esfuerzo' => 'campus_verde', 'puntos_base' => 15, 'frecuencia_limite' => 'daily', 'max_por_periodo' => 3],
        ];

        foreach ($acciones as $accion) {
            $accion['activo'] = true;
            $accion['metadata'] = $accion['metadata'] ?? [];
            AccionPuntos::updateOrCreate(['codigo' => $accion['codigo']], $accion);
        }
    }
}
