<?php

namespace App\Events;

use App\Models\UsuarioFidelidad;
use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

class SaldoPuntosActualizado
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    public UsuarioFidelidad $usuario;
    public int $nuevoSaldo;
    public string $tipoMovimiento;
    public int $delta;

    public function __construct(UsuarioFidelidad $usuario, int $nuevoSaldo, string $tipoMovimiento, int $delta)
    {
        $this->usuario = $usuario;
        $this->nuevoSaldo = $nuevoSaldo;
        $this->tipoMovimiento = $tipoMovimiento;
        $this->delta = $delta;
    }
}
