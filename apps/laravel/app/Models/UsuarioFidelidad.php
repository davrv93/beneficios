<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class UsuarioFidelidad extends Model
{
    use HasFactory;

    protected $table = 'usuarios_fidelidad';

    protected $fillable = [
        'oauth_sub', 'codigo_upeu', 'username', 'email', 'nombres', 'apellidos',
        'tipo_usuario', 'sede', 'programa_academico', 'es_admin_fidelidad',
        'ultimo_acceso', 'latitud_actual', 'longitud_actual', 'ubicacion_actualizada_en',
    ];

    protected $casts = [
        'es_admin_fidelidad' => 'boolean',
        'ultimo_acceso' => 'datetime',
        'ubicacion_actualizada_en' => 'datetime',
        'latitud_actual' => 'decimal:7',
        'longitud_actual' => 'decimal:7',
    ];

    public function billetera(): HasOne
    {
        return $this->hasOne(BilleteraPuntos::class, 'usuario_id');
    }

    public function transacciones(): HasMany
    {
        return $this->hasMany(TransaccionPuntos::class, 'usuario_id');
    }

    public function canjes(): HasMany
    {
        return $this->hasMany(Canje::class, 'usuario_id');
    }

    public function nivelActual(): HasOne
    {
        return $this->hasOne(UsuarioNivel::class, 'usuario_id');
    }

    public function logros(): HasMany
    {
        return $this->hasMany(UsuarioMision::class, 'usuario_id');
    }

    public function alertasFraude(): HasMany
    {
        return $this->hasMany(AlertaFraude::class, 'usuario_id');
    }

    public function nombreCompleto(): string
    {
        return trim("{$this->nombres} {$this->apellidos}");
    }
}
