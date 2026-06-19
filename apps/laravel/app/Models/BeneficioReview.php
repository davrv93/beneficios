<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class BeneficioReview extends Model
{
    protected $table = 'beneficio_reviews';

    protected $fillable = [
        'usuario_id', 'beneficio_id', 'estrellas', 'comentario', 'puntos_otorgados',
    ];

    protected $casts = [
        'estrellas' => 'integer',
        'puntos_otorgados' => 'boolean',
    ];

    public function usuario(): BelongsTo
    {
        return $this->belongsTo(UsuarioFidelidad::class, 'usuario_id');
    }

    public function beneficio(): BelongsTo
    {
        return $this->belongsTo(Beneficio::class, 'beneficio_id');
    }
}
