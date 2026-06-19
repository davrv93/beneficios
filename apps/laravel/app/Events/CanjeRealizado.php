<?php

namespace App\Events;

use App\Models\Canje;
use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

class CanjeRealizado
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    public Canje $canje;

    public function __construct(Canje $canje)
    {
        $this->canje = $canje;
    }
}
