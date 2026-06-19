<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Beneficio extends Model
{
    use HasFactory;

    protected $table = 'beneficios';

    public const TIPO_DIGITAL = 'digital';
    public const TIPO_FISICO = 'fisico';

    public const MODO_PUNTOS = 'puntos';
    public const MODO_MIXTO = 'mixto';

    protected $fillable = [
        'categoria_id', 'marca_id', 'nombre', 'slug', 'descripcion', 'imagen_url',
        'tipo', 'modo_canje', 'puntos_requeridos', 'precio_efectivo_complemento',
        'stock', 'stock_ilimitado', 'vigencia_inicio', 'vigencia_fin',
        'segmento_objetivo', 'nivel_minimo_requerido', 'activo', 'destacado',
        'tasa_breakage_estimada', 'subtitulo', 'etiquetas', 'es_recompensa_universidad',
        'tipo_recompensa_universidad', 'campus', 'prioridad_geo', 'metadata',
    ];

    protected $casts = [
        'puntos_requeridos' => 'integer',
        'precio_efectivo_complemento' => 'decimal:2',
        'stock' => 'integer',
        'stock_ilimitado' => 'boolean',
        'vigencia_inicio' => 'date',
        'vigencia_fin' => 'date',
        'activo' => 'boolean',
        'destacado' => 'boolean',
        'tasa_breakage_estimada' => 'decimal:2',
        'etiquetas' => 'array',
        'es_recompensa_universidad' => 'boolean',
        'metadata' => 'array',
        'prioridad_geo' => 'integer',
    ];

    public function categoria(): BelongsTo
    {
        return $this->belongsTo(CategoriaBeneficio::class, 'categoria_id');
    }

    public function marca(): BelongsTo
    {
        return $this->belongsTo(Marca::class, 'marca_id');
    }

    public function nivelMinimo(): BelongsTo
    {
        return $this->belongsTo(NivelFidelidad::class, 'nivel_minimo_requerido');
    }

    public function canjes(): HasMany
    {
        return $this->hasMany(Canje::class, 'beneficio_id');
    }

    public function vouchers(): HasMany
    {
        return $this->hasMany(VoucherDigital::class, 'beneficio_id');
    }

    public function tiendas()
    {
        return $this->hasManyThrough(TiendaFisica::class, Marca::class, 'id', 'marca_id', 'marca_id', 'id');
    }

    public function vigente(): bool
    {
        $hoy = now()->toDateString();
        $inicioOk = ! $this->vigencia_inicio || $this->vigencia_inicio->toDateString() <= $hoy;
        $finOk = ! $this->vigencia_fin || $this->vigencia_fin->toDateString() >= $hoy;
        return $this->activo && $inicioOk && $finOk;
    }

    public function disponible(): bool
    {
        return $this->stock_ilimitado || $this->stock > 0;
    }
}
