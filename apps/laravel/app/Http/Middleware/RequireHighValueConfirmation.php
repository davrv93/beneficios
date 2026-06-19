<?php

namespace App\Http\Middleware;

use App\Models\Beneficio;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;

/**
 * Para canjes cuyo costo en puntos supere el umbral de "alto valor"
 * (FIDELIDAD_CANJE_ALTO_VALOR_PUNTOS), exige un código de confirmación
 * de 6 dígitos previamente enviado por email/push (ver
 * App\Http\Controllers\Api\Redemption\TwoFactorController), simulando
 * una validación en dos pasos sin depender de un proveedor SMS externo.
 */
class RequireHighValueConfirmation
{
    public function handle(Request $request, Closure $next)
    {
        $beneficioId = $request->input('beneficio_id');
        $beneficio = Beneficio::find($beneficioId);

        if (! $beneficio) {
            return $next($request);
        }

        $umbral = (int) config('fidelidad.canje_alto_valor_puntos', 5000);

        if ($beneficio->puntos_requeridos < $umbral) {
            return $next($request);
        }

        $usuario = $request->attributes->get('upeu_user');
        $codigoEnviado = $request->input('confirmacion_2fa_codigo');

        if (! $codigoEnviado) {
            return response()->json([
                'message' => 'Este canje requiere confirmación de seguridad (2FA) por ser de alto valor.',
                'requiere_2fa' => true,
                'accion' => 'Solicita un código en POST /api/redemption/2fa/solicitar y reenvía la petición con confirmacion_2fa_codigo.',
            ], 428); // 428 Precondition Required
        }

        $cacheKey = "2fa:canje:{$usuario->id}";
        $codigoValido = Cache::get($cacheKey);

        if (! $codigoValido || $codigoValido !== $codigoEnviado) {
            return response()->json(['message' => 'Código de confirmación inválido o expirado.'], 401);
        }

        Cache::forget($cacheKey);

        return $next($request);
    }
}
