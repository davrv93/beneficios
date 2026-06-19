<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

/**
 * Verifica que el token tenga el scope requerido (ej. 'write' para
 * canjes, 'read' para consultas). Uso: ->middleware('oauth.scope:write')
 */
class CheckOAuthScope
{
    public function handle(Request $request, Closure $next, string $scope)
    {
        $claims = $request->attributes->get('upeu_claims', []);
        $tokenScopes = explode(' ', $claims['scope'] ?? '');

        if (! in_array($scope, $tokenScopes, true)) {
            return response()->json([
                'message' => "El token no tiene el scope requerido: {$scope}",
            ], 403);
        }

        return $next($request);
    }
}
