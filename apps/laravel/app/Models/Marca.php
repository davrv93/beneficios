<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Marca extends Model
{
    use HasFactory;

    protected $table = 'marcas';

    protected $fillable = ['nombre', 'slug', 'logo_url', 'descripcion', 'activo'];

    protected $casts = ['activo' => 'boolean'];

    public function beneficios(): HasMany
    {
        return $this->hasMany(Beneficio::class, 'marca_id');
    }

    public function tiendas(): HasMany
    {
        return $this->hasMany(TiendaFisica::class, 'marca_id');
    }
}
