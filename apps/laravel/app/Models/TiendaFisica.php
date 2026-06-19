<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class TiendaFisica extends Model
{
    use HasFactory;

    protected $table = 'tiendas_fisicas';

    protected $fillable = [
        'marca_id', 'nombre', 'direccion', 'latitud', 'longitud',
        'radio_notificacion_metros', 'activo', 'campus', 'referencia_campus', 'horario', 'telefono', 'metadata',
    ];

    protected $casts = [
        'latitud' => 'decimal:7',
        'longitud' => 'decimal:7',
        'activo' => 'boolean',
        'metadata' => 'array',
    ];

    public function marca(): BelongsTo
    {
        return $this->belongsTo(Marca::class, 'marca_id');
    }

    /**
     * Distancia Haversine en metros respecto a un punto dado.
     * Se usa en consultas raw para "beneficios cerca de mí".
     */
    public static function selectDistanciaSql(float $lat, float $lng): string
    {
        return "(6371000 * acos(cos(radians({$lat})) * cos(radians(latitud)) *
            cos(radians(longitud) - radians({$lng})) + sin(radians({$lat})) * sin(radians(latitud))))";
    }
}
