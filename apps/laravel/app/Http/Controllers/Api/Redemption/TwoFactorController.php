<?php

namespace App\Http\Controllers\Api\Redemption;

use App\Http\Controllers\Controller;
use App\Services\NotificacionService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;

class TwoFactorController extends Controller
{
    public function __construct(protected NotificacionService $notificaciones)
    {
    }

    /**
     * POST /api/redemption/2fa/solicitar
     * Genera un código de 6 dígitos válido por 5 minutos y lo envía
     * por notificación in-app/push/email al usuario.
     */
    public function solicitar(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');

        $codigo = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
        Cache::put("2fa:canje:{$usuario->id}", $codigo, now()->addMinutes(5));

        $this->notificaciones->enviar(
            $usuario, 'canje_confirmado', 'Código de confirmación',
            "Tu código de confirmación para el canje de alto valor es: {$codigo}. Válido por 5 minutos.",
            [], 'push'
        );

        return response()->json([
            'message' => 'Código de confirmación enviado. Válido por 5 minutos.',
        ]);
    }
}
