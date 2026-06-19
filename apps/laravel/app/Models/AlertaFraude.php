<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class AlertaFraude extends Model
{
    use HasFactory;

    protected $table = 'alertas_fraude';

    public const TIPO_ACUMULACION_MASIVA = 'acumulacion_masiva_ventana_corta';
    public const TIPO_CANJE_ALTO_VALOR_SIN_2FA = 'canje_alto_valor_sin_2fa';
    public const TIPO_MULTIPLES_DISPOSITIVOS = 'multiples_dispositivos_sospechosos';
    public const TIPO_VELOCIDAD_GEOGRAFICA = 'velocidad_geografica_imposible';

    public const ESTADO_ABIERTA = 'abierta';
    public const ESTADO_REVISADA_FALSO_POSITIVO = 'revisada_falso_positivo';
    public const ESTADO_CONFIRMADA = 'confirmada';
    public const ESTADO_CUENTA_BLOQUEADA = 'cuenta_bloqueada';

    protected $fillable = [
        'usuario_id', 'tipo', 'severidad', 'estado', 'descripcion',
        'datos_contexto', 'revisada_por_admin_id', 'revisada_en',
    ];

    protected $casts = [
        'datos_contexto' => 'array',
        'revisada_en' => 'datetime',
    ];

    public function usuario(): BelongsTo
    {
        return $this->belongsTo(UsuarioFidelidad::class, 'usuario_id');
    }
}
