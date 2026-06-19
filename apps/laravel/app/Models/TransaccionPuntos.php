<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Libro mayor (ledger) inmutable de movimientos de puntos. Cada fila es
 * un evento: acumulación, canje, expiración o ajuste manual. El saldo
 * de la billetera se deriva/cachea desde aquí. Implementa FIFO de
 * expiración vía 'puntos_restantes' por lote de acumulación.
 */
class TransaccionPuntos extends Model
{
    use HasFactory;

    protected $table = 'transacciones_puntos';

    public const TIPO_ACUMULACION = 'acumulacion';
    public const TIPO_CANJE = 'canje';
    public const TIPO_EXPIRACION = 'expiracion';
    public const TIPO_AJUSTE = 'ajuste';
    public const TIPO_REVERSA = 'reversa';

    protected $fillable = [
        'usuario_id', 'tipo', 'puntos', 'puntos_restantes', 'origen',
        'referencia_externa', 'regla_acumulacion_id', 'canje_id',
        'descripcion', 'fecha_expiracion', 'metadata',
    ];

    protected $casts = [
        'puntos' => 'integer',
        'puntos_restantes' => 'integer',
        'fecha_expiracion' => 'datetime',
        'metadata' => 'array',
    ];

    public function usuario(): BelongsTo
    {
        return $this->belongsTo(UsuarioFidelidad::class, 'usuario_id');
    }

    public function canje(): BelongsTo
    {
        return $this->belongsTo(Canje::class, 'canje_id');
    }

    public function reglaAcumulacion(): BelongsTo
    {
        return $this->belongsTo(ReglaAcumulacion::class, 'regla_acumulacion_id');
    }
}
