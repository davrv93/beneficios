<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Regla configurable de acumulación de puntos. Soporta una regla
 * "base" (sin categoría, sin fechas: ratio global) y reglas de
 * campaña (multiplicadores por categoría/marca y ventana de fechas),
 * ej. "x2 puntos en Tecnología el fin de semana".
 */
class ReglaAcumulacion extends Model
{
    use HasFactory;

    protected $table = 'reglas_acumulacion';

    protected $fillable = [
        'nombre', 'ratio_puntos_por_moneda', 'multiplicador', 'categoria_id',
        'marca_id', 'segmento_objetivo', 'dias_semana_aplicable',
        'vigencia_inicio', 'vigencia_fin', 'prioridad', 'activo',
    ];

    protected $casts = [
        'ratio_puntos_por_moneda' => 'decimal:4',
        'multiplicador' => 'decimal:2',
        'dias_semana_aplicable' => 'array',
        'vigencia_inicio' => 'datetime',
        'vigencia_fin' => 'datetime',
        'prioridad' => 'integer',
        'activo' => 'boolean',
    ];

    public function categoria(): BelongsTo
    {
        return $this->belongsTo(CategoriaBeneficio::class, 'categoria_id');
    }

    public function marca(): BelongsTo
    {
        return $this->belongsTo(Marca::class, 'marca_id');
    }

    public function transacciones(): HasMany
    {
        return $this->hasMany(TransaccionPuntos::class, 'regla_acumulacion_id');
    }

    public function aplicaHoy(): bool
    {
        $ahora = now();
        if ($this->vigencia_inicio && $ahora->lt($this->vigencia_inicio)) return false;
        if ($this->vigencia_fin && $ahora->gt($this->vigencia_fin)) return false;

        if (! empty($this->dias_semana_aplicable)) {
            $diaActual = strtolower($ahora->locale('en')->dayName);
            if (! in_array($diaActual, $this->dias_semana_aplicable, true)) {
                return false;
            }
        }
        return $this->activo;
    }
}
