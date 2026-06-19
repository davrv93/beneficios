<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class EnvioTrackingEvento extends Model
{
    use HasFactory;

    protected $table = 'envio_tracking_eventos';
    public $timestamps = false;

    protected $fillable = ['envio_id', 'estado', 'descripcion', 'ubicacion', 'ocurrido_en'];

    protected $casts = ['ocurrido_en' => 'datetime'];

    public function envio(): BelongsTo
    {
        return $this->belongsTo(EnvioTracking::class, 'envio_id');
    }
}
