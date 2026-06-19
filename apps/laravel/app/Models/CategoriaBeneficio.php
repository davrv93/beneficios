<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class CategoriaBeneficio extends Model
{
    use HasFactory;

    protected $table = 'categorias_beneficio';

    protected $fillable = ['nombre', 'slug', 'icono', 'orden', 'activo', 'grupo_catalogo', 'descripcion'];

    protected $casts = ['activo' => 'boolean'];

    public function beneficios(): HasMany
    {
        return $this->hasMany(Beneficio::class, 'categoria_id');
    }
}
