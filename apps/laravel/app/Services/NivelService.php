<?php

namespace App\Services;

use App\Models\NivelFidelidad;
use App\Models\UsuarioFidelidad;
use App\Models\UsuarioNivel;
use Illuminate\Support\Facades\DB;

/**
 * Gestiona el progreso de nivel (tier) de fidelidad de cada usuario,
 * calculado sobre una ventana anual móvil de puntos acumulados
 * (no el saldo disponible, sino el total ganado en el período).
 */
class NivelService
{
    public function __construct(protected NotificacionService $notificaciones)
    {
    }

    public function obtenerOcrearProgreso(UsuarioFidelidad $usuario): UsuarioNivel
    {
        $existente = UsuarioNivel::where('usuario_id', $usuario->id)->first();

        if ($existente && $existente->periodo_fin->isFuture()) {
            return $existente;
        }

        $nivelInicial = NivelFidelidad::where('activo', true)->orderBy('orden')->first();

        return DB::transaction(function () use ($usuario, $nivelInicial, $existente) {
            $datos = [
                'usuario_id' => $usuario->id,
                'nivel_id' => $existente?->nivel_id ?? $nivelInicial->id,
                'puntos_ventana_anual' => 0,
                'periodo_inicio' => now()->startOfDay(),
                'periodo_fin' => now()->addYear()->startOfDay(),
            ];

            return UsuarioNivel::updateOrCreate(['usuario_id' => $usuario->id], $datos);
        });
    }

    /**
     * Suma puntos a la ventana anual del usuario y recalcula su tier.
     * Se llama tras cada acumulación de puntos por compra.
     */
    public function registrarPuntosGanados(UsuarioFidelidad $usuario, int $puntos): void
    {
        $progreso = $this->obtenerOcrearProgreso($usuario);
        $progreso->increment('puntos_ventana_anual', $puntos);
        $this->recalcularNivel($usuario, $progreso->fresh());
    }

    protected function recalcularNivel(UsuarioFidelidad $usuario, UsuarioNivel $progreso): void
    {
        $nivelCorrespondiente = NivelFidelidad::where('activo', true)
            ->where('puntos_minimos_anuales', '<=', $progreso->puntos_ventana_anual)
            ->orderByDesc('orden')
            ->first();

        if ($nivelCorrespondiente && $nivelCorrespondiente->id !== $progreso->nivel_id) {
            $subioDeNivel = $nivelCorrespondiente->orden > ($progreso->nivel?->orden ?? 0);
            $progreso->update(['nivel_id' => $nivelCorrespondiente->id]);

            if ($subioDeNivel) {
                $this->notificaciones->notificarNivelAlcanzado($usuario, $nivelCorrespondiente->nombre);
            }
        }
    }

    public function progresoSiguienteNivel(UsuarioFidelidad $usuario): array
    {
        $progreso = $this->obtenerOcrearProgreso($usuario);
        $nivelActual = $progreso->nivel;
        $siguiente = $nivelActual?->siguienteNivel();

        if (! $siguiente) {
            return [
                'nivel_actual' => $nivelActual?->nombre,
                'es_nivel_maximo' => true,
                'puntos_actuales' => $progreso->puntos_ventana_anual,
                'puntos_para_siguiente' => 0,
                'porcentaje_progreso' => 100,
            ];
        }

        $rango = $siguiente->puntos_minimos_anuales - $nivelActual->puntos_minimos_anuales;
        $avance = $progreso->puntos_ventana_anual - $nivelActual->puntos_minimos_anuales;
        $porcentaje = $rango > 0 ? min(100, max(0, round(($avance / $rango) * 100))) : 0;

        return [
            'nivel_actual' => $nivelActual->nombre,
            'siguiente_nivel' => $siguiente->nombre,
            'es_nivel_maximo' => false,
            'puntos_actuales' => $progreso->puntos_ventana_anual,
            'puntos_requeridos_siguiente' => $siguiente->puntos_minimos_anuales,
            'puntos_para_siguiente' => max(0, $siguiente->puntos_minimos_anuales - $progreso->puntos_ventana_anual),
            'porcentaje_progreso' => $porcentaje,
        ];
    }
}
