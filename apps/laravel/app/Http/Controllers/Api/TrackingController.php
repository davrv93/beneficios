<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Canje;
use App\Models\EnvioTracking;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;

class TrackingController extends Controller
{
    /**
     * GET /api/tracking/{canje}
     * El usuario consulta el estado de envío de su premio físico.
     */
    public function show(Request $request, Canje $canje)
    {
        $usuario = $request->attributes->get('upeu_user');
        if ($canje->usuario_id !== $usuario->id) {
            return response()->json(['message' => 'No autorizado.'], 403);
        }

        $envio = $canje->envio()->with('eventos')->first();
        if (! $envio) {
            return response()->json(['message' => 'Este canje no tiene envío físico asociado.'], 404);
        }

        return response()->json($envio);
    }

    /**
     * PATCH /api/admin/tracking/{envio}
     * El admin/almacén actualiza el estado del envío. Agrega un
     * evento a la línea de tiempo y notifica al usuario en tiempo real.
     */
    public function actualizarEstado(Request $request, EnvioTracking $envio)
    {
        $datos = $request->validate([
            'estado' => 'required|in:registrado,en_almacen,despachado,en_ruta,entregado,fallido',
            'descripcion' => 'nullable|string',
            'ubicacion' => 'nullable|string',
            'transportista' => 'nullable|string',
            'numero_guia' => 'nullable|string',
        ]);

        $envio->update([
            'estado_actual' => $datos['estado'],
            'transportista' => $datos['transportista'] ?? $envio->transportista,
            'numero_guia' => $datos['numero_guia'] ?? $envio->numero_guia,
            'fecha_entrega_real' => $datos['estado'] === 'entregado' ? now() : $envio->fecha_entrega_real,
        ]);

        $envio->eventos()->create([
            'estado' => $datos['estado'],
            'descripcion' => $datos['descripcion'] ?? "Estado actualizado a {$datos['estado']}",
            'ubicacion' => $datos['ubicacion'] ?? null,
            'ocurrido_en' => now(),
        ]);

        if ($datos['estado'] === 'entregado') {
            $envio->canje->update(['estado' => Canje::ESTADO_ENTREGADO]);
        } elseif ($datos['estado'] === 'despachado') {
            $envio->canje->update(['estado' => Canje::ESTADO_ENVIADO]);
        }

        $this->emitirActualizacionAlSocket($envio);

        return response()->json(['message' => 'Estado de envío actualizado.', 'envio' => $envio->fresh('eventos')]);
    }

    protected function emitirActualizacionAlSocket(EnvioTracking $envio): void
    {
        try {
            $url = rtrim(config('services.socket.internal_url'), '/') . '/internal/emit';
            Http::withToken(config('services.socket.emit_token'))->timeout(3)->post($url, [
                'room' => "usuario:{$envio->canje->usuario_id}",
                'event' => 'envio:actualizado',
                'payload' => [
                    'canje_id' => $envio->canje_id,
                    'estado' => $envio->estado_actual,
                ],
            ]);
        } catch (\Throwable $e) {
            \Illuminate\Support\Facades\Log::warning('No se pudo emitir actualización de envío al socket', ['error' => $e->getMessage()]);
        }
    }
}
