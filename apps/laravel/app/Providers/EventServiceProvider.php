<?php

namespace App\Providers;

use App\Events\CanjeRealizado;
use App\Events\SaldoPuntosActualizado;
use App\Listeners\EmitirSaldoActualizadoAlSocket;
use App\Listeners\ProcesarCanjeRealizado;
use Illuminate\Auth\Events\Registered;
use Illuminate\Auth\Listeners\SendEmailVerificationNotification;
use Illuminate\Foundation\Support\Providers\EventServiceProvider as ServiceProvider;

class EventServiceProvider extends ServiceProvider
{
    protected $listen = [
        Registered::class => [
            SendEmailVerificationNotification::class,
        ],
        SaldoPuntosActualizado::class => [
            EmitirSaldoActualizadoAlSocket::class,
        ],
        CanjeRealizado::class => [
            ProcesarCanjeRealizado::class,
        ],
    ];

    public function boot()
    {
    }

    public function shouldDiscoverEvents()
    {
        return false;
    }
}
