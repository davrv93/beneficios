<?php

namespace App\Services;

use App\Models\Mision;
use App\Models\UsuarioFidelidad;
use App\Models\UsuarioMision;
use Illuminate\Support\Facades\DB;

/**
 * Evalúa y actualiza el progreso de misiones/retos del usuario
 * (ej. "Completa 3 compras este mes y gana 500 puntos extra") tras
 * eventos relevantes: compra registrada, canje realizado.
 */
class MisionService
{
    public function __construct(protected PuntosService $puntos, protected NotificacionService $notificaciones)
    {
    }

    public function registrarEvento(UsuarioFidelidad $usuario, string $tipoEvento, ?int $categoriaId = null): void
    {
        $misiones = Mision::where('tipo', $tipoEvento)->where('activo', true)->get()
            ->filter(fn (Mision $m) => $m->vigente());

        foreach ($misiones as $mision) {
            if ($mision->tipo === Mision::TIPO_CATEGORIA_ESPECIFICA
                && $mision->categoria_objetivo_id
                && $mision->categoria_objetivo_id !== $categoriaId) {
                continue;
            }

            $this->avanzarProgreso($usuario, $mision);
        }
    }

    protected function avanzarProgreso(UsuarioFidelidad $usuario, Mision $mision): void
    {
        DB::transaction(function () use ($usuario, $mision) {
            $progreso = UsuarioMision::firstOrCreate(
                ['usuario_id' => $usuario->id, 'mision_id' => $mision->id],
                ['progreso_actual' => 0, 'completada' => false, 'recompensa_otorgada' => false]
            );

            if ($progreso->completada) {
                return;
            }

            $progreso->increment('progreso_actual');
            $progreso->refresh();

            if ($progreso->progreso_actual >= $mision->meta_valor && ! $progreso->completada) {
                $progreso->update(['completada' => true, 'completada_en' => now()]);

                if (! $progreso->recompensa_otorgada) {
                    $this->puntos->acreditarPuntos(
                        usuario: $usuario,
                        puntos: $mision->puntos_recompensa,
                        origen: 'mision',
                        descripcion: "Recompensa por completar misión '{$mision->nombre}'"
                    );
                    $progreso->update(['recompensa_otorgada' => true]);

                    $this->notificaciones->notificarMisionCompletada($usuario, $mision->nombre, $mision->puntos_recompensa);
                }
            }
        });
    }
}
