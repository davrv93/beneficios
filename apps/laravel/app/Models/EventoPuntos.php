<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class EventoPuntos extends Model
{
    protected $table = 'eventos_puntos';

    protected $fillable = [
        'usuario_id', 'accion_codigo', 'referencia', 'valor', 'puntos_otorgados',
        'estado', 'aplicado_en', 'metadata',
    ];

    protected $casts = [
        'valor' => 'integer',
        'puntos_otorgados' => 'integer',
        'aplicado_en' => 'datetime',
        'metadata' => 'array',
    ];

    public function usuario(): BelongsTo
    {
        return $this->belongsTo(UsuarioFidelidad::class, 'usuario_id');
    }
}
