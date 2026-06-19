<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

/**
 * Clúster de usuarios (manual o por criterio guardado) usado para
 * dirigir beneficios y misiones a un subconjunto específico
 * (ej. "usuarios inactivos últimos 60 días").
 */
class SegmentoUsuario extends Model
{
    use HasFactory;

    protected $table = 'segmentos_usuario';

    protected $fillable = ['nombre', 'slug', 'descripcion', 'criterio_json', 'es_dinamico', 'activo'];

    protected $casts = [
        'criterio_json' => 'array',
        'es_dinamico' => 'boolean',
        'activo' => 'boolean',
    ];

    public function usuarios(): BelongsToMany
    {
        return $this->belongsToMany(
            UsuarioFidelidad::class,
            'segmento_usuario_miembros',
            'segmento_id',
            'usuario_id'
        )->withTimestamps();
    }
}
