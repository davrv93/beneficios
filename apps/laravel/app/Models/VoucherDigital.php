<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasOne;

/**
 * Pool de códigos/cupones digitales pre-cargados por el admin para un
 * beneficio. Al canjear, se asigna atómicamente (SELECT...FOR UPDATE)
 * el primer voucher 'disponible' al canje, evitando doble asignación.
 */
class VoucherDigital extends Model
{
    use HasFactory;

    protected $table = 'vouchers_digitales';

    public const ESTADO_DISPONIBLE = 'disponible';
    public const ESTADO_ASIGNADO = 'asignado';
    public const ESTADO_USADO = 'usado';
    public const ESTADO_EXPIRADO = 'expirado';

    protected $fillable = [
        'beneficio_id', 'codigo', 'tipo_codigo', 'estado',
        'canje_id', 'fecha_expiracion', 'fecha_uso',
    ];

    protected $casts = [
        'fecha_expiracion' => 'datetime',
        'fecha_uso' => 'datetime',
    ];

    public function beneficio(): BelongsTo
    {
        return $this->belongsTo(Beneficio::class, 'beneficio_id');
    }

    public function canje(): BelongsTo
    {
        return $this->belongsTo(Canje::class, 'canje_id');
    }
}
