<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Estado de gamificación de un usuario: nivel actual, puntos acumulados
 * en la ventana anual vigente (para recalcular el tier), y progreso
 * hacia el siguiente nivel.
 */
class UsuarioNivel extends Model
{
    use HasFactory;

    protected $table = 'usuarios_niveles';

    protected $fillable = [
        'usuario_id', 'nivel_id', 'puntos_ventana_anual', 'periodo_inicio', 'periodo_fin',
    ];

    protected $casts = [
        'puntos_ventana_anual' => 'integer',
        'periodo_inicio' => 'date',
        'periodo_fin' => 'date',
    ];

    public function usuario(): BelongsTo
    {
        return $this->belongsTo(UsuarioFidelidad::class, 'usuario_id');
    }

    public function nivel(): BelongsTo
    {
        return $this->belongsTo(NivelFidelidad::class, 'nivel_id');
    }
}
