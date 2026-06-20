<?php

return [
    'mailgun' => [
        'domain' => env('MAILGUN_DOMAIN'),
        'secret' => env('MAILGUN_SECRET'),
        'endpoint' => env('MAILGUN_ENDPOINT', 'api.mailgun.net'),
    ],

    'oauth' => [
        'server_url' => env('OAUTH_SERVER_URL', 'http://django-oauth:8000'),
        'introspection_url' => env('OAUTH_INTROSPECTION_URL', 'http://django-oauth:8000/o/introspect/'),
        'client_id' => env('OAUTH_CLIENT_ID'),
        'client_secret' => env('OAUTH_CLIENT_SECRET'),
        'token_cache_ttl' => env('OAUTH_TOKEN_CACHE_TTL', 60),
    ],

    'socket' => [
        'internal_url' => env('SOCKET_INTERNAL_URL', 'http://socket:39600'),
        'emit_token' => env('SOCKET_EMIT_TOKEN'),
    ],
];
