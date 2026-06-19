<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\DispositivoPush;
use App\Models\NotificacionEnviada;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    public function index(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');

        $notificaciones = NotificacionEnviada::where('usuario_id', $usuario->id)
            ->orderByDesc('created_at')
            ->paginate((int) $request->input('per_page', 20));

        return response()->json($notificaciones);
    }

    public function marcarLeida(Request $request, NotificacionEnviada $notificacion)
    {
        $usuario = $request->attributes->get('upeu_user');
        if ($notificacion->usuario_id !== $usuario->id) {
            return response()->json(['message' => 'No autorizado.'], 403);
        }

        $notificacion->update(['leida' => true]);
        return response()->json(['message' => 'Notificación marcada como leída.']);
    }

    /**
     * POST /api/notifications/dispositivos
     * Registra/actualiza el push token del dispositivo (Flutter FCM/APNs).
     */
    public function registrarDispositivo(Request $request)
    {
        $request->validate([
            'push_token' => 'required|string',
            'plataforma' => 'required|in:android,ios,web',
        ]);

        $usuario = $request->attributes->get('upeu_user');

        $dispositivo = DispositivoPush::updateOrCreate(
            ['usuario_id' => $usuario->id, 'push_token' => $request->input('push_token')],
            ['plataforma' => $request->input('plataforma'), 'activo' => true, 'ultimo_uso' => now()]
        );

        return response()->json(['message' => 'Dispositivo registrado.', 'dispositivo' => $dispositivo]);
    }

    /**
     * POST /api/notifications/ubicacion
     * Actualiza la última ubicación conocida del usuario (para
     * notificaciones push geolocalizadas de "beneficio cerca de ti").
     */
    public function actualizarUbicacion(Request $request)
    {
        $request->validate([
            'lat' => 'required|numeric|between:-90,90',
            'lng' => 'required|numeric|between:-180,180',
        ]);

        $usuario = $request->attributes->get('upeu_user');

        app(\App\Services\FraudeService::class)->evaluarVelocidadGeografica(
            $usuario, (float) $request->input('lat'), (float) $request->input('lng')
        );

        $usuario->update([
            'latitud_actual' => $request->input('lat'),
            'longitud_actual' => $request->input('lng'),
            'ubicacion_actualizada_en' => now(),
        ]);

        return response()->json(['message' => 'Ubicación actualizada.']);
    }
}
