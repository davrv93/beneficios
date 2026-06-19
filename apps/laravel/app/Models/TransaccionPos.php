<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

/**
 * Registro crudo de cada transacción de compra recibida desde el
 * POS/ERP/CRM externo, antes de procesar la acumulación de puntos.
 * Permite idempotencia (referencia_externa única) y auditoría.
 */
class TransaccionPos extends Model
{
    use HasFactory;

    protected $table = 'transacciones_pos';

    public const ESTADO_RECIBIDO = 'recibido';
    public const ESTADO_PROCESADO = 'procesado';
    public const ESTADO_RECHAZADO = 'rechazado';
    public const ESTADO_EN_REVISION_FRAUDE = 'en_revision_fraude';

    protected $fillable = [
        'usuario_codigo_upeu', 'usuario_id', 'sistema_origen', 'referencia_externa',
        'monto', 'moneda', 'categoria_id', 'marca_id', 'tienda_fisica_id',
        'estado', 'puntos_otorgados', 'payload_original', 'procesado_en',
    ];

    protected $casts = [
        'monto' => 'decimal:2',
        'puntos_otorgados' => 'integer',
        'payload_original' => 'array',
        'procesado_en' => 'datetime',
    ];
}
