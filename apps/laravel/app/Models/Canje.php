<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Canje extends Model
{
    use HasFactory;

    protected $table = 'canjes';

    public const ESTADO_PENDIENTE_PAGO = 'pendiente_pago';
    public const ESTADO_CONFIRMADO = 'confirmado';
    public const ESTADO_EN_PREPARACION = 'en_preparacion';
    public const ESTADO_ENVIADO = 'enviado';
    public const ESTADO_ENTREGADO = 'entregado';
    public const ESTADO_USADO = 'usado';
    public const ESTADO_EXPIRADO = 'expirado';
    public const ESTADO_CANCELADO = 'cancelado';

    protected $fillable = [
        'usuario_id', 'beneficio_id', 'codigo_canje', 'modo_canje',
        'puntos_utilizados', 'monto_efectivo_pagado', 'moneda',
        'pasarela_pago_id', 'pasarela_pago_referencia', 'estado',
        'qr_payload', 'requiere_2fa', 'confirmado_2fa_en',
        'fecha_expiracion_cupon', 'fecha_uso', 'metadata',
    ];

    protected $casts = [
        'puntos_utilizados' => 'integer',
        'monto_efectivo_pagado' => 'decimal:2',
        'requiere_2fa' => 'boolean',
        'confirmado_2fa_en' => 'datetime',
        'fecha_expiracion_cupon' => 'datetime',
        'fecha_uso' => 'datetime',
        'metadata' => 'array',
    ];

    public function usuario(): BelongsTo
    {
        return $this->belongsTo(UsuarioFidelidad::class, 'usuario_id');
    }

    public function beneficio(): BelongsTo
    {
        return $this->belongsTo(Beneficio::class, 'beneficio_id');
    }

    public function voucher(): HasOne
    {
        return $this->hasOne(VoucherDigital::class, 'canje_id');
    }

    public function envio(): HasOne
    {
        return $this->hasOne(EnvioTracking::class, 'canje_id');
    }

    public function esActivo(): bool
    {
        return in_array($this->estado, [
            self::ESTADO_CONFIRMADO, self::ESTADO_EN_PREPARACION, self::ESTADO_ENVIADO,
        ], true);
    }
}
