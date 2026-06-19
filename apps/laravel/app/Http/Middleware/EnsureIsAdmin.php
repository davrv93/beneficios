<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

/**
 * Restringe rutas del panel administrativo a usuarios tipo 'colaborador'
 * que además tengan el flag es_admin_fidelidad en la tabla local.
 */
class EnsureIsAdmin
{
    public function handle(Request $request, Closure $next)
    {
        $usuario = $request->attributes->get('upeu_user');

        if (! $usuario || ! $usuario->es_admin_fidelidad) {
            return response()->json([
                'message' => 'No tienes permisos de administrador del programa de fidelidad.',
            ], 403);
        }

        return $next($request);
    }
}
