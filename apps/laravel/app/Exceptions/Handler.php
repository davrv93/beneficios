<?php

namespace App\Exceptions;

use Illuminate\Foundation\Exceptions\Handler as ExceptionHandler;
use Illuminate\Http\Request;
use Throwable;

class Handler extends ExceptionHandler
{
    protected $dontReport = [];

    protected $dontFlash = ['current_password', 'password', 'password_confirmation'];

    public function register()
    {
        $this->reportable(function (Throwable $e) {
        });
    }

    public function render($request, Throwable $exception)
    {
        if ($request->is('api/*') || $request->expectsJson()) {
            if ($exception instanceof \Illuminate\Validation\ValidationException) {
                return response()->json(['message' => 'Datos inválidos.', 'errors' => $exception->errors()], 422);
            }

            if ($exception instanceof \Illuminate\Database\Eloquent\ModelNotFoundException
                || $exception instanceof \Symfony\Component\HttpKernel\Exception\NotFoundHttpException) {
                return response()->json(['message' => 'Recurso no encontrado.'], 404);
            }

            if ($exception instanceof \Illuminate\Auth\AuthenticationException) {
                return response()->json(['message' => 'No autenticado.'], 401);
            }
        }

        return parent::render($request, $exception);
    }
}
