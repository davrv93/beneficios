<?php

namespace App\Services;

use App\Events\CanjeRealizado;
use App\Models\Beneficio;
use App\Models\Canje;
use App\Models\UsuarioFidelidad;
use App\Models\VoucherDigital;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Motor de canje: valida elegibilidad (stock, vigencia, nivel mínimo,
 * saldo), asigna atómicamente un voucher digital o crea el registro
 * de tracking para premios físicos, y descuenta los puntos vía
 * PuntosService dentro de la misma transacción de base de datos.
 */
class CanjeService
{
    public function __construct(
        protected PuntosService $puntos,
        protected FraudeService $fraude,
        protected NotificacionService $notificaciones,
    ) {
    }

    /**
     * @param array $datosPago Para canje mixto: ['pasarela_id' => ..., 'pasarela_referencia' => ..., 'monto' => ...]
     */
    public function canjear(UsuarioFidelidad $usuario, Beneficio $beneficio, array $datosPago = []): Canje
    {
        if (! $beneficio->vigente()) {
            throw new \DomainException('Este beneficio ya no está vigente.');
        }

        if (! $beneficio->disponible()) {
            throw new \DomainException('Este beneficio se agotó.');
        }

        if ($beneficio->nivel_minimo_requerido) {
            $nivelUsuario = $usuario->nivelActual?->nivel?->orden ?? 0;
            $nivelMinimo = $beneficio->nivelMinimo?->orden ?? 0;
            if ($nivelUsuario < $nivelMinimo) {
                throw new \DomainException("Necesitas el nivel '{$beneficio->nivelMinimo->nombre}' o superior para canjear este beneficio.");
            }
        }

        $esCanjeAltoValor = $beneficio->puntos_requeridos >= (int) config('fidelidad.canje_alto_valor_puntos', 5000);

        return DB::transaction(function () use ($usuario, $beneficio, $datosPago, $esCanjeAltoValor) {
            // Bloquea la fila del beneficio para evitar sobreventa de stock concurrente.
            $beneficioBloqueado = Beneficio::where('id', $beneficio->id)->lockForUpdate()->first();

            if (! $beneficioBloqueado->stock_ilimitado && $beneficioBloqueado->stock <= 0) {
                throw new \DomainException('Este beneficio se agotó.');
            }

            $montoEfectivo = $beneficioBloqueado->modo_canje === Beneficio::MODO_MIXTO
                ? (float) $beneficioBloqueado->precio_efectivo_complemento
                : 0;

            if ($montoEfectivo > 0 && empty($datosPago['pasarela_referencia'])) {
                throw new \DomainException('Este canje requiere completar el pago del monto en efectivo restante.');
            }

            $canje = Canje::create([
                'usuario_id' => $usuario->id,
                'beneficio_id' => $beneficioBloqueado->id,
                'codigo_canje' => $this->generarCodigoCanje(),
                'modo_canje' => $beneficioBloqueado->modo_canje,
                'puntos_utilizados' => $beneficioBloqueado->puntos_requeridos,
                'monto_efectivo_pagado' => $montoEfectivo,
                'pasarela_pago_id' => $datosPago['pasarela_id'] ?? null,
                'pasarela_pago_referencia' => $datosPago['pasarela_referencia'] ?? null,
                'estado' => Canje::ESTADO_CONFIRMADO,
                'requiere_2fa' => $esCanjeAltoValor,
                'fecha_expiracion_cupon' => now()->addDays(90),
            ]);

            // Descuenta puntos (lanza excepción si el saldo es insuficiente)
            $this->puntos->consumirPuntos(
                usuario: $usuario,
                puntos: $beneficioBloqueado->puntos_requeridos,
                origen: 'canje',
                canjeId: $canje->id,
                descripcion: "Canje de '{$beneficioBloqueado->nombre}'"
            );

            if (! $beneficioBloqueado->stock_ilimitado) {
                $beneficioBloqueado->decrement('stock');
            }

            if ($beneficioBloqueado->tipo === Beneficio::TIPO_DIGITAL) {
                $this->asignarVoucherDigital($canje, $beneficioBloqueado);
            } else {
                $this->crearTrackingEnvio($canje);
            }

            $this->fraude->evaluarTransaccionPuntos($usuario, 'canje_alto_valor', [
                'canje_id' => $canje->id,
                'puntos' => $beneficioBloqueado->puntos_requeridos,
                'es_alto_valor' => $esCanjeAltoValor,
            ]);

            event(new CanjeRealizado($canje->fresh(['beneficio', 'voucher', 'envio'])));

            return $canje->fresh(['beneficio', 'voucher', 'envio']);
        });
    }

    protected function asignarVoucherDigital(Canje $canje, Beneficio $beneficio): VoucherDigital
    {
        $voucher = VoucherDigital::where('beneficio_id', $beneficio->id)
            ->where('estado', VoucherDigital::ESTADO_DISPONIBLE)
            ->lockForUpdate()
            ->first();

        if (! $voucher) {
            throw new \DomainException('No hay cupones digitales disponibles en este momento. Contacta a soporte.');
        }

        $voucher->update([
            'estado' => VoucherDigital::ESTADO_ASIGNADO,
            'canje_id' => $canje->id,
        ]);

        $canje->update([
            'qr_payload' => $this->generarQrPayload($canje, $voucher),
        ]);

        return $voucher;
    }

    protected function crearTrackingEnvio(Canje $canje): void
    {
        $canje->envio()->create([
            'estado_actual' => 'registrado',
            'fecha_estimada_entrega' => now()->addDays(7),
        ]);

        $canje->envio->eventos()->create([
            'estado' => 'registrado',
            'descripcion' => 'Canje confirmado, pedido registrado para preparación.',
            'ocurrido_en' => now(),
        ]);
    }

    protected function generarCodigoCanje(): string
    {
        do {
            $codigo = 'UPEU-' . strtoupper(Str::random(8));
        } while (Canje::where('codigo_canje', $codigo)->exists());

        return $codigo;
    }

    protected function generarQrPayload(Canje $canje, VoucherDigital $voucher): string
    {
        return json_encode([
            'canje' => $canje->codigo_canje,
            'voucher' => $voucher->codigo,
            'usuario' => $canje->usuario_id,
            'emitido' => now()->toIso8601String(),
        ]);
    }

    public function marcarComoUsado(Canje $canje): Canje
    {
        if ($canje->estado === Canje::ESTADO_USADO) {
            throw new \DomainException('Este cupón ya fue utilizado anteriormente.');
        }

        if ($canje->fecha_expiracion_cupon && now()->gt($canje->fecha_expiracion_cupon)) {
            $canje->update(['estado' => Canje::ESTADO_EXPIRADO]);
            throw new \DomainException('Este cupón ya expiró.');
        }

        $canje->update(['estado' => Canje::ESTADO_USADO, 'fecha_uso' => now()]);

        if ($canje->voucher) {
            $canje->voucher->update(['estado' => VoucherDigital::ESTADO_USADO, 'fecha_uso' => now()]);
        }

        return $canje->fresh();
    }
}
