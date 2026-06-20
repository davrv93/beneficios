<?php

/**
 * El envío real de notificaciones del programa de fidelidad pasa por
 * NotificacionService (in-app + push + este canal de email). En DEV
 * el driver 'log' escribe los correos en storage/logs/laravel.log en
 * vez de enviarlos de verdad, útil para probar sin SMTP real.
 */
return [
    'default' => env('MAIL_MAILER', 'log'),

    'mailers' => [
        'smtp' => [
            'transport' => 'smtp',
            'host' => env('MAIL_HOST', 'mailhog'),
            'port' => env('MAIL_PORT', 1025),
            'encryption' => env('MAIL_ENCRYPTION'),
            'username' => env('MAIL_USERNAME'),
            'password' => env('MAIL_PASSWORD'),
            'timeout' => null,
        ],
        'log' => [
            'transport' => 'log',
            'channel' => env('MAIL_LOG_CHANNEL'),
        ],
    ],

    'from' => [
        'address' => env('MAIL_FROM_ADDRESS', 'fidelidad@upeu.edu.pe'),
        'name' => env('MAIL_FROM_NAME', 'UPeU Fidelidad'),
    ],
];
