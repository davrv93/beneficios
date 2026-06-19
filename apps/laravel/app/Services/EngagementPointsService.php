<?php

namespace App\Services;

use App\Models\AccionPuntos;
use App\Models\BeneficioReview;
use App\Models\EventoPuntos;
use App\Models\UsuarioFidelidad;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class EngagementPointsService
{
    public function __construct(protected PuntosService $puntos)
    {
    }

    public function accionesDisponibles()
    {
        return AccionPuntos::where('activo', true)
            ->orderBy('tipo_esfuerzo')
            ->orderBy('puntos_base')
            ->get();
    }

    public function aplicarAccion(UsuarioFidelidad $usuario, string $codigo, ?string $referencia = null, int $valor = 1, array $metadata = []): array
    {
        $accion = AccionPuntos::where('codigo', $codigo)->where('activo', true)->firstOrFail();
        $referencia = $referencia ?: $this->referenciaPorFrecuencia($accion->frecuencia_limite);
        $puntos = $this->calcularPuntos($accion, $valor, $metadata, $usuario);
        $conteoPeriodo = $this->conteoPeriodo($usuario, $accion->codigo, $accion->frecuencia_limite);

        if ($conteoPeriodo >= $accion->max_por_periodo) {
            return [
                'ok' => false,
                'estado' => 'limite_alcanzado',
                'message' => 'Ya alcanzaste el límite de esta acción para el periodo.',
                'puntos_otorgados' => 0,
            ];
        }

        return DB::transaction(function () use ($usuario, $accion, $referencia, $valor, $metadata, $puntos) {
            $existente = EventoPuntos::where('usuario_id', $usuario->id)
                ->where('accion_codigo', $accion->codigo)
                ->where('referencia', $referencia)
                ->lockForUpdate()
                ->first();

            if ($existente) {
                return [
                    'ok' => false,
                    'estado' => 'duplicado',
                    'message' => 'Esta acción ya fue registrada.',
                    'puntos_otorgados' => 0,
                    'evento' => $existente,
                ];
            }

            $evento = EventoPuntos::create([
                'usuario_id' => $usuario->id,
                'accion_codigo' => $accion->codigo,
                'referencia' => $referencia,
                'valor' => $valor,
                'puntos_otorgados' => $puntos,
                'estado' => $accion->requiere_validacion ? 'pendiente' : 'aplicado',
                'aplicado_en' => $accion->requiere_validacion ? null : now(),
                'metadata' => $metadata,
            ]);

            if (! $accion->requiere_validacion && $puntos > 0) {
                $this->puntos->acreditarPuntos(
                    usuario: $usuario,
                    puntos: $puntos,
                    origen: 'accion_' . $accion->codigo,
                    referenciaExterna: $referencia,
                    descripcion: $accion->nombre,
                );
            }

            return [
                'ok' => true,
                'estado' => $evento->estado,
                'message' => $accion->requiere_validacion
                    ? 'Registro recibido para validación.'
                    : "Ganaste {$puntos} puntos.",
                'puntos_otorgados' => $accion->requiere_validacion ? 0 : $puntos,
                'evento' => $evento,
            ];
        });
    }

    public function registrarReview(UsuarioFidelidad $usuario, int $beneficioId, int $estrellas, ?string $comentario = null): array
    {
        $review = BeneficioReview::updateOrCreate(
            ['usuario_id' => $usuario->id, 'beneficio_id' => $beneficioId],
            ['estrellas' => $estrellas, 'comentario' => $comentario]
        );

        if (! $review->puntos_otorgados && $estrellas >= 1) {
            $resultado = $this->aplicarAccion(
                $usuario,
                'feedback_comercio',
                'feedback:' . $beneficioId,
                1,
                ['beneficio_id' => $beneficioId, 'estrellas' => $estrellas]
            );
            if ($resultado['ok']) {
                $review->update(['puntos_otorgados' => true]);
            }
            return $resultado + ['review' => $review];
        }

        return [
            'ok' => true,
            'estado' => 'review_actualizado',
            'message' => 'Feedback actualizado.',
            'puntos_otorgados' => 0,
            'review' => $review,
        ];
    }

    protected function calcularPuntos(AccionPuntos $accion, int $valor, array $metadata, UsuarioFidelidad $usuario): int
    {
        if ($accion->codigo === 'checkin_diario') {
            $racha = $this->rachaCheckin($usuario) + 1;
            return $racha >= 5 ? (int) round($accion->puntos_base * 1.5) : $accion->puntos_base;
        }

        if ($accion->codigo === 'reto_pasos') {
            $pasos = max($valor, (int) ($metadata['steps'] ?? 0));
            return min(250, (int) floor($pasos / 1000) * $accion->puntos_base);
        }

        if ($accion->codigo === 'voluntariado_hora') {
            return max(1, $valor) * $accion->puntos_base;
        }

        return max(1, $valor) * $accion->puntos_base;
    }

    protected function rachaCheckin(UsuarioFidelidad $usuario): int
    {
        $dias = EventoPuntos::where('usuario_id', $usuario->id)
            ->where('accion_codigo', 'checkin_diario')
            ->where('estado', 'aplicado')
            ->where('created_at', '>=', now()->subDays(7)->startOfDay())
            ->pluck('referencia')
            ->map(function ($ref) { return Str::after($ref, 'dia:'); })
            ->unique()
            ->values()
            ->all();

        $racha = 0;
        for ($i = 1; $i <= 7; $i++) {
            $dia = now()->subDays($i)->toDateString();
            if (in_array($dia, $dias, true)) {
                $racha++;
            } else {
                break;
            }
        }
        return $racha;
    }

    protected function conteoPeriodo(UsuarioFidelidad $usuario, string $codigo, string $frecuencia): int
    {
        $query = EventoPuntos::where('usuario_id', $usuario->id)->where('accion_codigo', $codigo);
        if ($frecuencia === 'once') return $query->count();
        if ($frecuencia === 'daily') $query->whereDate('created_at', now()->toDateString());
        if ($frecuencia === 'weekly') $query->where('created_at', '>=', now()->startOfWeek());
        if ($frecuencia === 'monthly') $query->where('created_at', '>=', now()->startOfMonth());
        if ($frecuencia === 'semester') $query->where('created_at', '>=', $this->inicioSemestre());
        return $query->count();
    }

    protected function referenciaPorFrecuencia(string $frecuencia): string
    {
        if ($frecuencia === 'once') return 'once';
        if ($frecuencia === 'daily') return 'dia:' . now()->toDateString();
        if ($frecuencia === 'weekly') return 'semana:' . now()->format('o-W');
        if ($frecuencia === 'monthly') return 'mes:' . now()->format('Y-m');
        if ($frecuencia === 'semester') return 'semestre:' . $this->puntos->cicloAcademicoActual();
        return 'evento:' . Str::uuid();
    }

    protected function inicioSemestre()
    {
        $month = (int) now()->format('n');
        $year = (int) now()->format('Y');
        return $month <= 7 ? now()->setDate($year, 3, 1)->startOfDay() : now()->setDate($year, 8, 1)->startOfDay();
    }
}
