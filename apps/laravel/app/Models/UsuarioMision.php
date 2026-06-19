<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class UsuarioMision extends Model
{
    use HasFactory;

    protected $table = 'usuarios_misiones';

    protected $fillable = [
        'usuario_id', 'mision_id', 'progreso_actual', 'completada', 'completada_en', 'recompensa_otorgada',
    ];

    protected $casts = [
        'progreso_actual' => 'integer',
        'completada' => 'boolean',
        'completada_en' => 'datetime',
        'recompensa_otorgada' => 'boolean',
    ];

    public function usuario(): BelongsTo
    {
        return $this->belongsTo(UsuarioFidelidad::class, 'usuario_id');
    }

    public function mision(): BelongsTo
    {
        return $this->belongsTo(Mision::class, 'mision_id');
    }
}
