<?php

namespace App\Http\Middleware;

use App\Services\OAuthIntrospectionService;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

/**
 * Valida el access_token Bearer contra Django OAuth por introspeccion.
 *
 * No depende de cache Redis. La validacion de activo_fidelidad es tolerante
 * a formatos comunes: true, 1, "1", "true", "S", "SI", "ACTIVO".
 */
class OAuthUpeuAuthenticate
{
    protected OAuthIntrospectionService $introspection;

    public function __construct(OAuthIntrospectionService $introspection)
    {
        $this->introspection = $introspection;
    }

    public function handle(Request $request, Closure $next)
    {
        $token = $this->extractBearerToken($request);

        if (! $token) {
            return response()->json([
                'message' => 'Token de acceso no proporcionado.',
            ], 401);
        }

        $claims = $this->introspection->introspect($token);

        if (! $claims || empty($claims['active'])) {
            return response()->json([
                'message' => 'Token inválido o expirado.',
            ], 401);
        }

        $activoClaim = $claims['activo_fidelidad'] ?? ($claims['user']['activo_fidelidad'] ?? null);

        // Si el claim no vino, no bloqueamos por defecto. Esto evita falsos
        // negativos cuando accidentalmente se consulta el endpoint estándar
        // de oauth2_provider, que no incluye claims institucionales.
        if ($activoClaim === null) {
            Log::warning('Claim activo_fidelidad ausente en introspeccion OAuth; se permite acceso por defecto', [
                'sub' => $claims['sub'] ?? null,
                'username' => $claims['username'] ?? null,
                'keys' => array_keys($claims),
            ]);
        } elseif (! $this->toBoolean($activoClaim)) {
            Log::warning('Usuario bloqueado por activo_fidelidad=false', [
                'sub' => $claims['sub'] ?? null,
                'username' => $claims['username'] ?? null,
                'activo_fidelidad' => $activoClaim,
            ]);
            return response()->json([
                'message' => 'Tu cuenta está inactiva en el programa de fidelidad. Contacta a bienestar universitario.',
            ], 403);
        }

        $usuario = $this->introspection->resolveLocalUser($claims);

        $request->attributes->set('upeu_claims', $claims);
        $request->attributes->set('upeu_user', $usuario);
        $request->setUserResolver(fn () => $usuario);

        return $next($request);
    }

    protected function extractBearerToken(Request $request): ?string
    {
        $header = $request->header('Authorization', '');
        if (str_starts_with($header, 'Bearer ')) {
            return substr($header, 7);
        }
        return $request->query('access_token');
    }

    protected function toBoolean($value): bool
    {
        if (is_bool($value)) {
            return $value;
        }
        if (is_int($value) || is_float($value)) {
            return ((int) $value) === 1;
        }
        if (is_string($value)) {
            return in_array(strtolower(trim($value)), ['1', 'true', 't', 'yes', 'y', 'si', 'sí', 's', 'activo', 'active'], true);
        }
        return ! empty($value);
    }
}
