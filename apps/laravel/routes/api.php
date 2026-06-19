<?php

use App\Http\Controllers\Api\Admin\CatalogAdminController;
use App\Http\Controllers\Api\Admin\DashboardController;
use App\Http\Controllers\Api\Admin\FraudeController;
use App\Http\Controllers\Api\Admin\PointActionAdminController;
use App\Http\Controllers\Api\Admin\ReglaAcumulacionController;
use App\Http\Controllers\Api\Admin\SegmentoController;
use App\Http\Controllers\Api\Auth\AuthController;
use App\Http\Controllers\Api\Catalog\CatalogController;
use App\Http\Controllers\Api\Gamification\GamificationController;
use App\Http\Controllers\Api\Integration\PosSyncController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\Points\PointsActionController;
use App\Http\Controllers\Api\Redemption\RedemptionController;
use App\Http\Controllers\Api\Redemption\TwoFactorController;
use App\Http\Controllers\Api\TrackingController;
use App\Http\Controllers\Api\Wallet\WalletController;
use App\Http\Controllers\Api\Admin\IdentityImportController;
use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\Redemption\QrPrizeValidationController;


/*
|--------------------------------------------------------------------------
| API Routes — Programa de Fidelidad UPeU
|--------------------------------------------------------------------------
| Todas bajo /api (prefijo agregado por RouteServiceProvider).
| Autenticación: middleware 'oauth.upeu' valida el Bearer token contra
| Django vía introspección RFC 7662.
*/

Route::get('/health', fn () => response()->json(['status' => 'ok', 'service' => 'laravel-fidelidad', 'time' => now()]));

// ── Auth (proxy hacia Django OAuth) ──────────────────────────────────────
Route::prefix('auth')->group(function () {
    Route::post('/login', [AuthController::class, 'login']);
    Route::post('/refresh', [AuthController::class, 'refresh']);
    Route::post('/register', [AuthController::class, 'register']);
    Route::get('/me', [AuthController::class, 'me'])->middleware('oauth.upeu');
});

// ── Integración POS/ERP/CRM (server-to-server, API key) ─────────────────
Route::prefix('integration')->middleware('pos.apikey')->group(function () {
    Route::post('/pos/transaccion', [PosSyncController::class, 'recibirTransaccion']);
});

// ── Catálogo público (requiere sesión de usuario para personalización
//    por nivel, pero es de solo lectura) ─────────────────────────────────
Route::prefix('catalog')->middleware('oauth.upeu')->group(function () {
    Route::get('/inteligente', [CatalogController::class, 'inteligente']);
    Route::get('/recompensas-universidad', [CatalogController::class, 'recompensasUniversidad']);
    Route::get('/beneficios', [CatalogController::class, 'index']);
    Route::get('/beneficios/{beneficio}', [CatalogController::class, 'show']);
    Route::get('/categorias', [CatalogController::class, 'categorias']);
    Route::get('/marcas', [CatalogController::class, 'marcas']);
    Route::get('/cerca-de-mi', [CatalogController::class, 'cercaDeMi']);
});

// ── Billetera de puntos ───────────────────────────────────────────────
Route::prefix('wallet')->middleware(['oauth.upeu', 'oauth.scope:read'])->group(function () {
    Route::get('/', [WalletController::class, 'index']);
    Route::get('/transacciones', [WalletController::class, 'transacciones']);
    Route::get('/recompensas', [WalletController::class, 'recompensasUniversidad']);
    Route::get('/proximos-a-vencer', [WalletController::class, 'proximosAVencer']);
});


// ── Acciones para ganar puntos por interacción con ecosistema ───────────────
Route::prefix('points')->middleware(['oauth.upeu', 'oauth.scope:write'])->group(function () {
    Route::get('/actions', [PointsActionController::class, 'acciones']);
    Route::post('/claim', [PointsActionController::class, 'claim']);
    Route::post('/check-in', [PointsActionController::class, 'checkin']);
    Route::post('/review-benefit', [PointsActionController::class, 'review']);
    Route::post('/qr-event', [PointsActionController::class, 'qrEvent']);
    Route::post('/wellness-steps', [PointsActionController::class, 'wellnessSteps']);
    Route::post('/recycling', [PointsActionController::class, 'recycling']);
});

// ── Motor de canje ───────────────────────────────────────────────────────
Route::prefix('redemption')->middleware(['oauth.upeu', 'oauth.scope:write', 'fraud.guard'])->group(function () {
    Route::post('/canjear', [RedemptionController::class, 'canjear'])->middleware('high.value.2fa');
    Route::post('/2fa/solicitar', [TwoFactorController::class, 'solicitar']);
    Route::get('/mis-cupones', [RedemptionController::class, 'misCupones']);
    Route::get('/{canje}', [RedemptionController::class, 'show']);
    Route::get('/{canje}/qr', [RedemptionController::class, 'qr']);
    Route::post('/{canje}/usar', [RedemptionController::class, 'marcarUsado']);
});

// ── Gamificación (niveles y misiones) ─────────────────────────────────
Route::prefix('gamification')->middleware('oauth.upeu')->group(function () {
    Route::get('/nivel', [GamificationController::class, 'nivel']);
    Route::get('/niveles', [GamificationController::class, 'niveles']);
    Route::get('/misiones', [GamificationController::class, 'misiones']);
});

// ── Notificaciones y geolocalización ───────────────────────────────────
Route::prefix('notifications')->middleware('oauth.upeu')->group(function () {
    Route::get('/', [NotificationController::class, 'index']);
    Route::patch('/{notificacion}/leida', [NotificationController::class, 'marcarLeida']);
    Route::post('/dispositivos', [NotificationController::class, 'registrarDispositivo']);
    Route::post('/ubicacion', [NotificationController::class, 'actualizarUbicacion']);
});

// ── Tracking de envíos (usuario) ────────────────────────────────────────
Route::middleware('oauth.upeu')->group(function () {
    Route::get('/tracking/{canje}', [TrackingController::class, 'show']);
});

// ── Panel administrador ───────────────────────────────────────────────
Route::prefix('admin')->middleware(['oauth.upeu', 'admin.upeu'])->group(function () {
    Route::apiResource('reglas-acumulacion', ReglaAcumulacionController::class)
        ->parameters(['reglas-acumulacion' => 'regla']);

    Route::get('/catalog/options', [CatalogAdminController::class, 'options']);
    Route::post('/catalog/categorias', [CatalogAdminController::class, 'storeCategoria']);
    Route::post('/catalog/marcas', [CatalogAdminController::class, 'storeMarca']);

    Route::apiResource('catalog', CatalogAdminController::class)
        ->parameters(['catalog' => 'beneficio']);
    Route::post('/catalog/{beneficio}/vouchers', [CatalogAdminController::class, 'cargarVouchers']);

    Route::apiResource('acciones-puntos', PointActionAdminController::class)
        ->parameters(['acciones-puntos' => 'acciones_punto']);

    Route::get('/segmentos', [SegmentoController::class, 'index']);
    Route::post('/segmentos', [SegmentoController::class, 'store']);
    Route::post('/segmentos/{segmento}/miembros', [SegmentoController::class, 'agregarMiembros']);
    Route::delete('/segmentos/{segmento}/miembros/{usuario}', [SegmentoController::class, 'quitarMiembro']);

    Route::get('/dashboard/resumen', [DashboardController::class, 'resumen']);
    Route::get('/dashboard/beneficios-populares', [DashboardController::class, 'beneficiosPopulares']);
    Route::get('/dashboard/costo-financiero', [DashboardController::class, 'costoFinancieroPuntos']);
    Route::get('/dashboard/segmentacion-usuarios', [DashboardController::class, 'segmentacionUsuarios']);

    Route::get('/fraude', [FraudeController::class, 'index']);
    Route::patch('/fraude/{alerta}/revisar', [FraudeController::class, 'revisar']);

    Route::patch('/tracking/{envio}', [TrackingController::class, 'actualizarEstado']);
});


Route::middleware(['auth:sanctum'])->prefix('redemption/validar-qr')->group(function () {
    Route::post('/preview', [QrPrizeValidationController::class, 'preview']);
    Route::post('/consume', [QrPrizeValidationController::class, 'consume']);
});


Route::prefix('admin/identity-import')->middleware(['oauth.upeu'])->group(function () {
    Route::get('/', [IdentityImportController::class, 'index']);
    Route::get('/jobs-table', [IdentityImportController::class, 'jobsTable']);
    Route::get('/detect-oauth', [IdentityImportController::class, 'detectOAuth']);
    Route::post('/upload', [IdentityImportController::class, 'store']);
    Route::get('/{batch}', [IdentityImportController::class, 'show'])->whereNumber('batch');
});

