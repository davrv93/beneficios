<?php

namespace App\Http\Controllers\Api\Redemption;

use App\Http\Controllers\Controller;
use App\Models\Beneficio;
use App\Models\Canje;
use App\Services\CanjeService;
use Endroid\QrCode\Builder\Builder;
use Endroid\QrCode\Encoding\Encoding;
use Endroid\QrCode\ErrorCorrectionLevel;
use Endroid\QrCode\RoundBlockSizeMode;
use Endroid\QrCode\Writer\PngWriter;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class RedemptionController extends Controller
{
    public function __construct(protected CanjeService $canjes)
    {
    }

    /**
     * POST /api/redemption/canjear
     * body: { beneficio_id, pasarela_id?, pasarela_referencia?, confirmacion_2fa_codigo? }
     *
     * Si el beneficio es de alto valor (>= FIDELIDAD_CANJE_ALTO_VALOR_PUNTOS),
     * el middleware 'high.value.2fa' exige confirmacion_2fa_codigo antes
     * de llegar aquí (lee beneficio_id del mismo body).
     */
    public function canjear(Request $request)
    {
        $request->validate(['beneficio_id' => 'required|integer|exists:beneficios,id']);

        $usuario = $request->attributes->get('upeu_user');
        $beneficio = Beneficio::findOrFail($request->input('beneficio_id'));

        try {
            $canje = $this->canjes->canjear($usuario, $beneficio, [
                'pasarela_id' => $request->input('pasarela_id'),
                'pasarela_referencia' => $request->input('pasarela_referencia'),
            ]);

            return response()->json([
                'message' => 'Canje realizado con éxito.',
                'canje' => $canje,
            ], 201);
        } catch (\DomainException $e) {
            return response()->json(['message' => $e->getMessage()], 422);
        } catch (\RuntimeException $e) {
            return response()->json(['message' => $e->getMessage()], 409);
        }
    }

    /**
     * GET /api/redemption/mis-cupones?estado=activos|usados|expirados
     */
    public function misCupones(Request $request)
    {
        $usuario = $request->attributes->get('upeu_user');

        $query = Canje::where('usuario_id', $usuario->id)
            ->with(['beneficio.marca', 'voucher', 'envio.eventos'])
            ->orderByDesc('created_at');

        switch ($request->query('estado')) {
            case 'activos':
                $query->whereIn('estado', [Canje::ESTADO_CONFIRMADO, Canje::ESTADO_EN_PREPARACION, Canje::ESTADO_ENVIADO, Canje::ESTADO_ENTREGADO]);
                break;
            case 'usados':
                $query->where('estado', Canje::ESTADO_USADO);
                break;
            case 'expirados':
                $query->whereIn('estado', [Canje::ESTADO_EXPIRADO, Canje::ESTADO_CANCELADO]);
                break;
        }

        return response()->json($query->paginate((int) $request->input('per_page', 20)));
    }

    public function show(Request $request, Canje $canje)
    {
        $usuario = $request->attributes->get('upeu_user');

        if ($canje->usuario_id !== $usuario->id && ! $usuario->es_admin_fidelidad) {
            return response()->json(['message' => 'No autorizado.'], 403);
        }

        $canje->load(['beneficio.marca', 'voucher', 'envio.eventos']);
        return response()->json($canje);
    }

    /**
     * GET /api/redemption/{canje}/qr
     * Devuelve el código QR del canje como imagen PNG, generada en el
     * servidor a partir de qr_payload. Pensado tanto para mostrarse en
     * <img src="..."> en la web/app como para que un comercio lo escanee
     * desde un dispositivo que no corre el frontend (p. ej. un lector
     * dedicado apuntando directo a esta URL con el Bearer token).
     *
     * Solo disponible si el canje ya tiene voucher digital asignado
     * (qr_payload no es nulo); los premios físicos no usan QR.
     */
    public function qr(Request $request, Canje $canje)
    {
        $usuario = $request->attributes->get('upeu_user');

        if ($canje->usuario_id !== $usuario->id && ! $usuario->es_admin_fidelidad) {
            return response()->json(['message' => 'No autorizado.'], 403);
        }

        if (! $canje->qr_payload) {
            return response()->json(['message' => 'Este canje no tiene un código QR asociado.'], 404);
        }

        $tamano = (int) $request->query('size', 320);
        $tamano = max(120, min($tamano, 800));

        $resultado = Builder::create()
            ->writer(new PngWriter())
            ->writerOptions([])
            ->data($canje->qr_payload)
            ->encoding(new Encoding('UTF-8'))
            ->errorCorrectionLevel(ErrorCorrectionLevel::Medium)
            ->size($tamano)
            ->margin(10)
            ->roundBlockSizeMode(RoundBlockSizeMode::Margin)
            ->build();

        return new Response($resultado->getString(), 200, [
            'Content-Type' => $resultado->getMimeType(),
            'Cache-Control' => 'private, max-age=86400',
        ]);
    }

    /**
     * POST /api/redemption/{canje}/marcar-usado
     * Uso típico: el comercio escanea el QR y llama este endpoint
     * (en producción debería requerir un token de comercio, no el del usuario).
     */
    public function marcarUsado(Request $request, Canje $canje)
    {
        try {
            $canje = $this->canjes->marcarComoUsado($canje);
            return response()->json(['message' => 'Cupón marcado como usado.', 'canje' => $canje]);
        } catch (\DomainException $e) {
            return response()->json(['message' => $e->getMessage()], 422);
        }
    }

    /**
     * GET /api/redemption/{canje}/tracking
     * Seguimiento de envío para premios físicos.
     */
    public function tracking(Request $request, Canje $canje)
    {
        $usuario = $request->attributes->get('upeu_user');

        if ($canje->usuario_id !== $usuario->id) {
            return response()->json(['message' => 'No autorizado.'], 403);
        }

        $canje->load('envio.eventos');

        if (! $canje->envio) {
            return response()->json(['message' => 'Este canje no tiene un envío físico asociado.'], 404);
        }

        return response()->json($canje->envio);
    }
}
