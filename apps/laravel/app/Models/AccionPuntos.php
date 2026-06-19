<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AccionPuntos extends Model
{
    protected $table = 'acciones_puntos';

    protected $fillable = [
        'codigo', 'nombre', 'descripcion', 'tipo_esfuerzo', 'puntos_base',
        'frecuencia_limite', 'max_por_periodo', 'requiere_validacion', 'activo', 'metadata',
    ];

    protected $casts = [
        'puntos_base' => 'integer',
        'max_por_periodo' => 'integer',
        'requiere_validacion' => 'boolean',
        'activo' => 'boolean',
        'metadata' => 'array',
    ];
}
