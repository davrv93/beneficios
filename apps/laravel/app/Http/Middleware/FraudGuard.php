<?php

namespace App\Http\Middleware;

use App\Models\AlertaFraude;
use Closure;
use Illuminate\Http\Request;

/**
 * Bloquea operaciones sensibles (canje) si el usuario tiene una
 * alerta de fraude en estado 'cuenta_bloqueada'.
 */
class FraudGuard
{
    public function handle(Request $request, Closure $next)
    {
        $usuario = $request->attributes->get('upeu_user');

        if (! $usuario) {
            return $next($request);
        }

        $bloqueado = AlertaFraude::where('usuario_id', $usuario->id)
            ->where('estado', AlertaFraude::ESTADO_CUENTA_BLOQUEADA)
            ->exists();

        if ($bloqueado) {
            return response()->json([
                'message' => 'Tu cuenta está temporalmente restringida por actividad sospechosa. Contacta a bienestar universitario.',
            ], 403);
        }

        return $next($request);
    }
}
