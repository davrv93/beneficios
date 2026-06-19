<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Mision extends Model
{
    use HasFactory;

    protected $table = 'misiones';

    public const TIPO_COMPRAS_COUNT = 'compras_count';
    public const TIPO_PUNTOS_ACUMULADOS = 'puntos_acumulados';
    public const TIPO_CANJES_COUNT = 'canjes_count';
    public const TIPO_CATEGORIA_ESPECIFICA = 'categoria_especifica';

    protected $fillable = [
        'nombre', 'descripcion', 'tipo', 'meta_valor', 'categoria_objetivo_id',
        'puntos_recompensa', 'periodo_inicio', 'periodo_fin', 'segmento_objetivo', 'activo',
    ];

    protected $casts = [
        'meta_valor' => 'integer',
        'puntos_recompensa' => 'integer',
        'periodo_inicio' => 'date',
        'periodo_fin' => 'date',
        'activo' => 'boolean',
    ];

    public function progresoUsuarios(): HasMany
    {
        return $this->hasMany(UsuarioMision::class, 'mision_id');
    }

    public function vigente(): bool
    {
        $hoy = now()->toDateString();
        return $this->activo
            && (! $this->periodo_inicio || $this->periodo_inicio->toDateString() <= $hoy)
            && (! $this->periodo_fin || $this->periodo_fin->toDateString() >= $hoy);
    }
}
