<?php

/**
 * El tiempo real del programa de fidelidad corre por el servicio
 * Node + Socket.IO (apps/socket), NO por el sistema de broadcasting
 * nativo de Laravel. Este archivo existe únicamente porque
 * BroadcastServiceProvider (registrado en config/app.php) lo requiere
 * para arrancar sin errores.
 */
return [
    'default' => env('BROADCAST_DRIVER', 'null'),

    'connections' => [
        'null' => [
            'driver' => 'null',
        ],
    ],
];
