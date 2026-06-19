<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class NivelFidelidad extends Model
{
    use HasFactory;

    protected $table = 'niveles_fidelidad';

    protected $fillable = [
        'nombre', 'slug', 'orden', 'puntos_minimos_anuales', 'color_hex',
        'icono', 'beneficios_descripcion', 'multiplicador_acumulacion', 'activo',
    ];

    protected $casts = [
        'orden' => 'integer',
        'puntos_minimos_anuales' => 'integer',
        'multiplicador_acumulacion' => 'decimal:2',
        'activo' => 'boolean',
    ];

    public function usuariosEnNivel(): HasMany
    {
        return $this->hasMany(UsuarioNivel::class, 'nivel_id');
    }

    public function siguienteNivel(): ?self
    {
        return static::where('orden', '>', $this->orden)
            ->where('activo', true)
            ->orderBy('orden')
            ->first();
    }
}
