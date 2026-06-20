<?php

/**
 * Configuración mínima de autenticación nativa de Laravel. El programa
 * de fidelidad NO usa este sistema para autenticar usuarios finales
 * (eso lo resuelve OAuthUpeuAuthenticate vía introspección contra
 * Django); este archivo existe porque varios Service Providers del
 * propio framework (incluido el de broadcasting) leen config('auth.*')
 * al arrancar, y su ausencia causa errores confusos de boot.
 */
return [
    'defaults' => [
        'guard' => 'web',
        'passwords' => 'users',
    ],

    'guards' => [
        'web' => [
            'driver' => 'session',
            'provider' => 'users',
        ],
    ],

    'providers' => [
        'users' => [
            'driver' => 'eloquent',
            'model' => App\Models\UsuarioFidelidad::class,
        ],
    ],

    'passwords' => [
        'users' => [
            'provider' => 'users',
            'table' => 'password_resets',
            'expire' => 60,
            'throttle' => 60,
        ],
    ],

    'password_timeout' => 10800,
];
