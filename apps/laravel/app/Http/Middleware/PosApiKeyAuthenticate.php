<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

/**
 * Autenticación server-to-server simple por API key para el webhook
 * de sincronización POS/ERP/CRM. No usa OAuth de Django porque no
 * representa a un usuario final sino a un sistema externo confiable.
 */
class PosApiKeyAuthenticate
{
    public function handle(Request $request, Closure $next)
    {
        $key = $request->header('X-POS-API-KEY');
        $valida = config('fidelidad.pos_api_key');

        if (! $valida || $key !== $valida) {
            return response()->json(['message' => 'API key inválida o no proporcionada.'], 401);
        }

        return $next($request);
    }
}
