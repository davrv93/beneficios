<?php

namespace App\Services;

use App\Models\UsuarioFidelidad;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Cliente de introspeccion OAuth2 contra Django.
 *
 * No usa Cache::remember ni Redis. Cada request protegido consulta la ruta
 * personalizada /api/introspect/ para recibir claims UPeU completos,
 * especialmente activo_fidelidad.
 */
class OAuthIntrospectionService
{
    protected string $introspectionUrl;
    protected string $clientId;
    protected string $clientSecret;

    public function __construct()
    {
        $this->introspectionUrl = config('services.oauth.introspection_url');
        $this->clientId = config('services.oauth.client_id');
        $this->clientSecret = config('services.oauth.client_secret');
    }

    /**
     * Devuelve los claims del token o null si no se pudo validar.
     */
    public function introspect(string $token): ?array
    {
        try {
            $response = Http::asForm()
                ->withBasicAuth($this->clientId, $this->clientSecret)
                ->timeout(8)
                ->post($this->introspectionUrl, [
                    'token' => $token,
                ]);

            if ($response->failed()) {
                Log::warning('Introspeccion OAuth fallo', [
                    'url' => $this->introspectionUrl,
                    'status' => $response->status(),
                    'body' => substr((string) $response->body(), 0, 500),
                ]);
                return ['active' => false];
            }

            $claims = $response->json();
            if (! is_array($claims)) {
                Log::warning('Introspeccion OAuth no devolvio JSON valido', [
                    'url' => $this->introspectionUrl,
                    'body' => substr((string) $response->body(), 0, 500),
                ]);
                return ['active' => false];
            }

            Log::debug('Claims OAuth recibidos desde Django', [
                'url' => $this->introspectionUrl,
                'active' => $claims['active'] ?? null,
                'sub' => $claims['sub'] ?? null,
                'username' => $claims['username'] ?? null,
                'activo_fidelidad' => $claims['activo_fidelidad'] ?? null,
                'keys' => array_keys($claims),
            ]);

            return $claims;
        } catch (\Throwable $e) {
            Log::error('Error consultando Authorization Server Django', [
                'url' => $this->introspectionUrl,
                'error' => $e->getMessage(),
            ]);
            return ['active' => false];
        }
    }

    /**
     * Crea o actualiza el espejo local del usuario (UsuarioFidelidad).
     */
    public function resolveLocalUser(array $claims): UsuarioFidelidad
    {
        $oauthSub = isset($claims['sub']) ? (string) $claims['sub'] : null;
        $codigoUpeu = isset($claims['codigo_upeu']) ? (string) $claims['codigo_upeu'] : null;
        $username = $claims['username'] ?? null;
        $email = $claims['email'] ?? null;

        $usuario = null;

        if ($oauthSub) {
            $usuario = UsuarioFidelidad::where('oauth_sub', $oauthSub)->first();
        }

        if (!$usuario && $codigoUpeu) {
            $usuario = UsuarioFidelidad::where('codigo_upeu', $codigoUpeu)->first();
        }

        if (!$usuario && $username) {
            $usuario = UsuarioFidelidad::where('username', $username)->first();
        }

        if (!$usuario && $email) {
            $usuario = UsuarioFidelidad::where('email', $email)->first();
        }

        if (!$usuario) {
            $usuario = new UsuarioFidelidad();
        }

        $usuario->oauth_sub = $oauthSub;
        $usuario->codigo_upeu = $codigoUpeu;
        $usuario->username = $username;
        $usuario->email = $email;
        $usuario->nombres = $claims['first_name'] ?? $usuario->nombres ?? '';
        $usuario->apellidos = $claims['last_name'] ?? $usuario->apellidos ?? '';
        $usuario->tipo_usuario = $claims['tipo_usuario'] ?? $usuario->tipo_usuario ?? 'estudiante';
        $usuario->sede = $claims['sede'] ?? $usuario->sede ?? 'Lima';
        $usuario->programa_academico = $claims['programa_academico'] ?? $usuario->programa_academico ?? '';
        $usuario->ultimo_acceso = now();

        $usuario->save();

        return $usuario;
    }
}
