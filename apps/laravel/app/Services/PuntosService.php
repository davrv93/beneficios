<?php

namespace App\Services;

use App\Events\SaldoPuntosActualizado;
use App\Models\BilleteraPuntos;
use App\Models\ReglaAcumulacion;
use App\Models\TransaccionPuntos;
use App\Models\UsuarioFidelidad;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

/**
 * Motor central de puntos: aplica reglas de acumulación, mantiene el
 * ledger inmutable (transacciones_puntos), actualiza el saldo
 * desnormalizado en billeteras_puntos, y resuelve expiración FIFO
 * (los lotes más antiguos vencen/se consumen primero).
 *
 * Todas las operaciones de saldo van dentro de una transacción de BD
 * con bloqueo de fila sobre la billetera para evitar condiciones de
 * carrera ante requests concurrentes del mismo usuario.
 */
class PuntosService
{
    public function __construct(protected NotificacionService $notificaciones)
    {
    }

    /**
     * Calcula y acredita puntos por una compra, aplicando la mejor
     * regla de acumulación vigente (mayor prioridad que matchea
     * categoría/marca/segmento/fecha).
     */
    public function acumularPorCompra(
        UsuarioFidelidad $usuario,
        float $monto,
        ?int $categoriaId = null,
        ?int $marcaId = null,
        ?string $referenciaExterna = null,
        string $origen = 'pos'
    ): TransaccionPuntos {
        $regla = $this->resolverMejorRegla($categoriaId, $marcaId, $usuario);

        $ratio = $regla?->ratio_puntos_por_moneda ?? (float) config('fidelidad.ratio_default', 1);
        $multiplicador = $regla?->multiplicador ?? 1.0;

        $puntos = (int) floor($monto * $ratio * $multiplicador);

        if ($puntos <= 0) {
            $puntos = 0;
        }

        return $this->acreditarPuntos(
            usuario: $usuario,
            puntos: $puntos,
            origen: $origen,
            referenciaExterna: $referenciaExterna,
            reglaId: $regla?->id,
            descripcion: $regla
                ? "Compra acumulada con regla '{$regla->nombre}'"
                : 'Compra acumulada con ratio base'
        );
    }

    /**
     * Encuentra la regla de mayor prioridad vigente que aplica al
     * contexto de la transacción (categoría/marca específicas tienen
     * prioridad sobre la regla general).
     */
    protected function resolverMejorRegla(?int $categoriaId, ?int $marcaId, UsuarioFidelidad $usuario): ?ReglaAcumulacion
    {
        $candidatas = ReglaAcumulacion::where('activo', true)
            ->where(function ($q) use ($categoriaId) {
                $q->whereNull('categoria_id')->orWhere('categoria_id', $categoriaId);
            })
            ->where(function ($q) use ($marcaId) {
                $q->whereNull('marca_id')->orWhere('marca_id', $marcaId);
            })
            ->orderByDesc('prioridad')
            ->get();

        foreach ($candidatas as $regla) {
            if ($regla->aplicaHoy()) {
                return $regla;
            }
        }

        return null;
    }

    /**
     * Acredita puntos directamente (usado por compras, misiones,
     * ajustes manuales de admin, bonos de bienvenida, etc).
     */
    public function acreditarPuntos(
        UsuarioFidelidad $usuario,
        int $puntos,
        string $origen,
        ?string $referenciaExterna = null,
        ?int $reglaId = null,
        ?string $descripcion = null,
        ?string $tipo = TransaccionPuntos::TIPO_ACUMULACION
    ): TransaccionPuntos {
        if ($puntos <= 0) {
            throw new \InvalidArgumentException('Los puntos a acreditar deben ser mayores a cero.');
        }

        return DB::transaction(function () use ($usuario, $puntos, $origen, $referenciaExterna, $reglaId, $descripcion, $tipo) {
            $billetera = BilleteraPuntos::where('usuario_id', $usuario->id)->lockForUpdate()->firstOrCreate(
                ['usuario_id' => $usuario->id]
            );

            $fechaExpiracion = $this->fechaExpiracionPuntos();

            $transaccion = TransaccionPuntos::create([
                'usuario_id' => $usuario->id,
                'tipo' => $tipo,
                'puntos' => $puntos,
                'puntos_restantes' => $tipo === TransaccionPuntos::TIPO_ACUMULACION ? $puntos : 0,
                'origen' => $origen,
                'referencia_externa' => $referenciaExterna,
                'regla_acumulacion_id' => $reglaId,
                'descripcion' => $descripcion,
                'fecha_expiracion' => $tipo === TransaccionPuntos::TIPO_ACUMULACION ? $fechaExpiracion : null,
                'ciclo_academico' => $tipo === TransaccionPuntos::TIPO_ACUMULACION ? $this->cicloAcademicoActual() : null,
                'caduca_semestre' => $tipo === TransaccionPuntos::TIPO_ACUMULACION,
            ]);

            $billetera->increment('saldo_actual', $puntos);
            $billetera->increment('puntos_acumulados_total', $puntos);

            event(new SaldoPuntosActualizado($usuario, $billetera->fresh()->saldo_actual, 'acumulacion', $puntos));

            return $transaccion;
        });
    }

    /**
     * Consume puntos del saldo del usuario aplicando FIFO sobre los
     * lotes de acumulación más antiguos (los que vencen primero se
     * gastan primero). Lanza excepción si el saldo es insuficiente.
     */
    public function consumirPuntos(UsuarioFidelidad $usuario, int $puntos, string $origen, ?int $canjeId = null, ?string $descripcion = null): TransaccionPuntos
    {
        if ($puntos <= 0) {
            throw new \InvalidArgumentException('Los puntos a consumir deben ser mayores a cero.');
        }

        return DB::transaction(function () use ($usuario, $puntos, $origen, $canjeId, $descripcion) {
            $billetera = BilleteraPuntos::where('usuario_id', $usuario->id)->lockForUpdate()->firstOrFail();

            if ($billetera->saldo_actual < $puntos) {
                throw new \RuntimeException('Saldo de puntos insuficiente para esta operación.');
            }

            $lotes = TransaccionPuntos::where('usuario_id', $usuario->id)
                ->where('tipo', TransaccionPuntos::TIPO_ACUMULACION)
                ->where('puntos_restantes', '>', 0)
                ->orderBy('fecha_expiracion')
                ->lockForUpdate()
                ->get();

            $restante = $puntos;
            foreach ($lotes as $lote) {
                if ($restante <= 0) break;
                $consumirDeLote = min($lote->puntos_restantes, $restante);
                $lote->decrement('puntos_restantes', $consumirDeLote);
                $restante -= $consumirDeLote;
            }

            $transaccion = TransaccionPuntos::create([
                'usuario_id' => $usuario->id,
                'tipo' => TransaccionPuntos::TIPO_CANJE,
                'puntos' => -$puntos,
                'puntos_restantes' => 0,
                'origen' => $origen,
                'canje_id' => $canjeId,
                'descripcion' => $descripcion,
            ]);

            $billetera->decrement('saldo_actual', $puntos);
            $billetera->increment('puntos_canjeados_total', $puntos);

            event(new SaldoPuntosActualizado($usuario, $billetera->fresh()->saldo_actual, 'canje', -$puntos));

            return $transaccion;
        });
    }


    public function cicloAcademicoActual(): string
    {
        $now = now();
        $year = (int) $now->format('Y');
        $month = (int) $now->format('n');
        return $year . '-' . ($month <= 7 ? '1' : '2');
    }

    public function fechaExpiracionPuntos()
    {
        if (config('fidelidad.puntos_expiracion_modo', 'semestre') !== 'semestre') {
            $mesesExpiracion = (int) config('fidelidad.puntos_expiracion_meses', 12);
            return now()->addMonths($mesesExpiracion);
        }

        $now = now();
        $year = (int) $now->format('Y');
        $month = (int) $now->format('n');

        // Ciclo 1 vence al iniciar agosto; ciclo 2 vence al iniciar marzo del año siguiente.
        if ($month <= 7) {
            return now()->setDate($year, 8, 1)->startOfDay();
        }

        return now()->setDate($year + 1, 3, 1)->startOfDay();
    }

    /**
     * Job programado (scheduler diario): expira lotes vencidos y
     * descuenta del saldo. Se ejecuta vía App\Console\Commands\ExpirarPuntosVencidos.
     */
    public function expirarLotesVencidos(): int
    {
        $totalExpirados = 0;

        TransaccionPuntos::where('tipo', TransaccionPuntos::TIPO_ACUMULACION)
            ->where('puntos_restantes', '>', 0)
            ->where('fecha_expiracion', '<', now())
            ->chunkById(200, function ($lotes) use (&$totalExpirados) {
                foreach ($lotes as $lote) {
                    DB::transaction(function () use ($lote, &$totalExpirados) {
                        $billetera = BilleteraPuntos::where('usuario_id', $lote->usuario_id)->lockForUpdate()->first();
                        if (! $billetera) return;

                        $puntosAExpirar = min($lote->puntos_restantes, $billetera->saldo_actual);
                        if ($puntosAExpirar <= 0) return;

                        TransaccionPuntos::create([
                            'usuario_id' => $lote->usuario_id,
                            'tipo' => TransaccionPuntos::TIPO_EXPIRACION,
                            'puntos' => -$puntosAExpirar,
                            'puntos_restantes' => 0,
                            'origen' => 'expiracion_automatica',
                            'descripcion' => "Expiración de lote #{$lote->id}",
                        ]);

                        $lote->update(['puntos_restantes' => 0]);
                        $billetera->decrement('saldo_actual', $puntosAExpirar);
                        $billetera->increment('puntos_expirados_total', $puntosAExpirar);

                        $totalExpirados += $puntosAExpirar;

                        event(new SaldoPuntosActualizado(
                            $lote->usuario,
                            $billetera->fresh()->saldo_actual,
                            'expiracion',
                            -$puntosAExpirar
                        ));
                    });
                }
            });

        Log::info("Expiración de puntos completada. Total puntos expirados: {$totalExpirados}");
        return $totalExpirados;
    }
}
