<?php

namespace App\Http\Controllers\Api\Auth;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Validator;

/**
 * Proxy delgado hacia el Authorization Server Django. Laravel NO emite
 * tokens; solo reenvía credenciales al endpoint /o/token/ de Django
 * (grant_type=password para Flutter/SPA) y devuelve la respuesta tal
 * cual, para que el cliente solo necesite hablar con un dominio.
 */
class AuthController extends Controller
{
    public function login(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'username' => 'required|string',
            'password' => 'required|string',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        $response = Http::asForm()->post(
            rtrim(config('services.oauth.server_url'), '/') . '/o/token/',
            [
                'grant_type' => 'password',
                'username' => $request->input('username'),
                'password' => $request->input('password'),
                'client_id' => env('OAUTH_FLUTTER_CLIENT_ID', 'flutter-fidelidad-app'),
                'scope' => 'read write',
            ]
        );

        if ($response->failed()) {
            return response()->json([
                'message' => 'Credenciales inválidas.',
                'detalle' => $response->json('error_description', $response->json('error')),
            ], 401);
        }

        return response()->json($response->json());
    }

    public function refresh(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'refresh_token' => 'required|string',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        $response = Http::asForm()->post(
            rtrim(config('services.oauth.server_url'), '/') . '/o/token/',
            [
                'grant_type' => 'refresh_token',
                'refresh_token' => $request->input('refresh_token'),
                'client_id' => env('OAUTH_FLUTTER_CLIENT_ID', 'flutter-fidelidad-app'),
            ]
        );

        if ($response->failed()) {
            return response()->json(['message' => 'No se pudo renovar el token.'], 401);
        }

        return response()->json($response->json());
    }

    public function register(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'username' => 'required|string|min:3',
            'password' => 'required|string|min:8',
            'email' => 'required|email',
            'codigo_upeu' => 'required|string',
            'tipo_usuario' => 'nullable|in:estudiante,egresado,colaborador,externo',
            'first_name' => 'nullable|string',
            'last_name' => 'nullable|string',
        ]);

        if ($validator->fails()) {
            return response()->json(['errors' => $validator->errors()], 422);
        }

        $response = Http::post(
            rtrim(config('services.oauth.server_url'), '/') . '/api/register/',
            $request->all()
        );

        if ($response->failed()) {
            return response()->json($response->json(), $response->status());
        }

        return response()->json($response->json(), 201);
    }

    public function me(Request $request)
    {
        $claims = $request->attributes->get('upeu_claims');
        $usuario = $request->attributes->get('upeu_user');

        return response()->json([
            'usuario' => $usuario,
            'claims_oauth' => [
                'scope' => $claims['scope'] ?? null,
                'codigo_upeu' => $claims['codigo_upeu'] ?? null,
                'tipo_usuario' => $claims['tipo_usuario'] ?? null,
            ],
        ]);
    }
}
