<?php

namespace App\Services;

use App\Models\AlertaFraude;
use App\Models\TransaccionPuntos;
use App\Models\UsuarioFidelidad;
use Illuminate\Support\Facades\Log;

/**
 * Reglas heurísticas de prevención de fraude. Se ejecuta de forma
 * asíncrona/inline tras eventos sensibles (acumulación masiva, canje
 * de alto valor, cambios de ubicación inconsistentes). No bloquea la
 * operación principal salvo en el caso de canje de alto valor sin 2FA,
 * que se maneja en el middleware RequireHighValueConfirmation.
 */
class FraudeService
{
    public function __construct(protected NotificacionService $notificaciones)
    {
    }

    /**
     * Punto de entrada genérico llamado tras eventos de puntos/canje.
     */
    public function evaluarTransaccionPuntos(UsuarioFidelidad $usuario, string $contexto, array $datos = []): void
    {
        match ($contexto) {
            'acumulacion' => $this->evaluarAcumulacionMasiva($usuario),
            'canje_alto_valor' => $this->evaluarCanjeAltoValor($usuario, $datos),
            default => null,
        };
    }

    /**
     * Detecta acumulación masiva de puntos en una ventana de tiempo
     * corta (config: FIDELIDAD_FRAUDE_VENTANA_MINUTOS /
     * FIDELIDAD_FRAUDE_MAX_TRANSACCIONES / FIDELIDAD_FRAUDE_MAX_PUNTOS_VENTANA).
     */
    public function evaluarAcumulacionMasiva(UsuarioFidelidad $usuario): void
    {
        $ventanaMinutos = (int) config('fidelidad.fraude_ventana_minutos', 10);
        $maxTransacciones = (int) config('fidelidad.fraude_max_transacciones', 5);
        $maxPuntosVentana = (int) config('fidelidad.fraude_max_puntos_ventana', 2000);

        $desde = now()->subMinutes($ventanaMinutos);

        $recientes = TransaccionPuntos::where('usuario_id', $usuario->id)
            ->where('tipo', TransaccionPuntos::TIPO_ACUMULACION)
            ->where('created_at', '>=', $desde)
            ->get();

        $totalPuntos = $recientes->sum('puntos');
        $totalTransacciones = $recientes->count();

        if ($totalTransacciones > $maxTransacciones || $totalPuntos > $maxPuntosVentana) {
            $this->crearAlerta($usuario, AlertaFraude::TIPO_ACUMULACION_MASIVA, 'alta',
                "Se detectaron {$totalTransacciones} acumulaciones ({$totalPuntos} pts) en los últimos {$ventanaMinutos} minutos.",
                ['total_transacciones' => $totalTransacciones, 'total_puntos' => $totalPuntos, 'ventana_minutos' => $ventanaMinutos]
            );
        }
    }

    public function evaluarCanjeAltoValor(UsuarioFidelidad $usuario, array $datos): void
    {
        if (! empty($datos['es_alto_valor'])) {
            $this->crearAlerta($usuario, AlertaFraude::TIPO_CANJE_ALTO_VALOR_SIN_2FA, 'media',
                "Canje de alto valor registrado (canje #{$datos['canje_id']}, {$datos['puntos']} pts). Verificar 2FA.",
                $datos
            );
        }
    }

    /**
     * Heurística simple de velocidad geográfica imposible: si el
     * usuario reporta una ubicación que implicaría una velocidad de
     * desplazamiento físicamente inviable respecto a la anterior.
     */
    public function evaluarVelocidadGeografica(UsuarioFidelidad $usuario, float $lat, float $lng): void
    {
        if (! $usuario->latitud_actual || ! $usuario->ubicacion_actualizada_en) {
            return;
        }

        $distanciaKm = $this->haversineKm(
            (float) $usuario->latitud_actual, (float) $usuario->longitud_actual, $lat, $lng
        );

        $horasTranscurridas = max(
            $usuario->ubicacion_actualizada_en->diffInSeconds(now()) / 3600,
            0.01
        );

        $velocidadKmH = $distanciaKm / $horasTranscurridas;

        // Más rápido que un vuelo comercial promedio sostenido = sospechoso.
        if ($velocidadKmH > 900) {
            $this->crearAlerta($usuario, AlertaFraude::TIPO_VELOCIDAD_GEOGRAFICA, 'critica',
                "Cambio de ubicación físicamente improbable: {$distanciaKm}km en {$horasTranscurridas}h (~{$velocidadKmH}km/h).",
                ['distancia_km' => round($distanciaKm, 1), 'velocidad_kmh' => round($velocidadKmH, 1)]
            );
        }
    }

    protected function haversineKm(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $r = 6371;
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) ** 2 + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;
        return $r * 2 * atan2(sqrt($a), sqrt(1 - $a));
    }

    protected function crearAlerta(UsuarioFidelidad $usuario, string $tipo, string $severidad, string $descripcion, array $contexto): AlertaFraude
    {
        $alerta = AlertaFraude::create([
            'usuario_id' => $usuario->id,
            'tipo' => $tipo,
            'severidad' => $severidad,
            'estado' => AlertaFraude::ESTADO_ABIERTA,
            'descripcion' => $descripcion,
            'datos_contexto' => $contexto,
        ]);

        Log::warning("[FraudeService] Alerta generada: {$tipo} para usuario #{$usuario->id}", $contexto);
        $this->notificaciones->notificarAdminsAlertaFraude($alerta);

        return $alerta;
    }
}
