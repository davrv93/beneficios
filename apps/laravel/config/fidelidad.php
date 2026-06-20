<?php

/**
 * Parámetros de negocio del Programa de Fidelidad UPeU. Centralizar
 * aquí permite que el admin (vía panel + tabla de configuración a
 * futuro) ajuste reglas sin tocar código.
 */
return [
    'puntos_expiracion_meses' => env('FIDELIDAD_PUNTOS_EXPIRACION_MESES', 12),
    'puntos_expiracion_modo' => env('FIDELIDAD_PUNTOS_EXPIRACION_MODO', 'semestre'),
    'ratio_default' => env('FIDELIDAD_RATIO_DEFAULT', 1),
    'monto_minimo_canje_mixto' => env('FIDELIDAD_MONTO_MINIMO_CANJE_MIXTO', 0),

    'fraude_ventana_minutos' => env('FIDELIDAD_FRAUDE_VENTANA_MINUTOS', 10),
    'fraude_max_transacciones' => env('FIDELIDAD_FRAUDE_MAX_TRANSACCIONES', 5),
    'fraude_max_puntos_ventana' => env('FIDELIDAD_FRAUDE_MAX_PUNTOS_VENTANA', 2000),

    'canje_alto_valor_puntos' => env('FIDELIDAD_CANJE_ALTO_VALOR_PUNTOS', 5000),

    'pos_api_key' => env('FIDELIDAD_POS_API_KEY', 'pos-integration-key-dev-change-me'),

    'alerta_expiracion_dias' => [30, 7, 1],
];
