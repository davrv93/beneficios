<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Saldo agregado de puntos por usuario. Se mantiene desnormalizado
 * (saldo_actual) para lecturas O(1) en el dashboard de billetera;
 * la fuente de verdad histórica está en transacciones_puntos.
 */
class BilleteraPuntos extends Model
{
    use HasFactory;

    protected $table = 'billeteras_puntos';

    protected $fillable = [
        'usuario_id', 'saldo_actual', 'puntos_acumulados_total',
        'puntos_canjeados_total', 'puntos_expirados_total',
    ];

    protected $casts = [
        'saldo_actual' => 'integer',
        'puntos_acumulados_total' => 'integer',
        'puntos_canjeados_total' => 'integer',
        'puntos_expirados_total' => 'integer',
    ];

    public function usuario(): BelongsTo
    {
        return $this->belongsTo(UsuarioFidelidad::class, 'usuario_id');
    }

    public function proximosAVencer(int $diasUmbral = 30)
    {
        return TransaccionPuntos::where('usuario_id', $this->usuario_id)
            ->where('tipo', 'acumulacion')
            ->where('puntos_restantes', '>', 0)
            ->whereNotNull('fecha_expiracion')
            ->whereBetween('fecha_expiracion', [now(), now()->addDays($diasUmbral)])
            ->orderBy('fecha_expiracion')
            ->get();
    }
}
