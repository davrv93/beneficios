<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DispositivoPush extends Model
{
    use HasFactory;

    protected $table = 'dispositivos_push';

    protected $fillable = ['usuario_id', 'push_token', 'plataforma', 'activo', 'ultimo_uso'];

    protected $casts = ['activo' => 'boolean', 'ultimo_uso' => 'datetime'];

    public function usuario(): BelongsTo
    {
        return $this->belongsTo(UsuarioFidelidad::class, 'usuario_id');
    }
}
