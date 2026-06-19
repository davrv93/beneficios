<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class EnvioTracking extends Model
{
    use HasFactory;

    protected $table = 'envios_tracking';

    public const ESTADO_REGISTRADO = 'registrado';
    public const ESTADO_EN_ALMACEN = 'en_almacen';
    public const ESTADO_DESPACHADO = 'despachado';
    public const ESTADO_EN_RUTA = 'en_ruta';
    public const ESTADO_ENTREGADO = 'entregado';
    public const ESTADO_FALLIDO = 'fallido';

    protected $fillable = [
        'canje_id', 'transportista', 'numero_guia', 'estado_actual',
        'direccion_entrega', 'fecha_estimada_entrega', 'fecha_entrega_real',
    ];

    protected $casts = [
        'fecha_estimada_entrega' => 'date',
        'fecha_entrega_real' => 'datetime',
    ];

    public function canje(): BelongsTo
    {
        return $this->belongsTo(Canje::class, 'canje_id');
    }

    public function eventos(): HasMany
    {
        return $this->hasMany(EnvioTrackingEvento::class, 'envio_id')->orderBy('ocurrido_en');
    }
}
