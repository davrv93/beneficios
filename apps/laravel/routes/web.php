<?php

use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return response()->json([
        'service' => 'UPeU Fidelidad — Laravel API',
        'docs' => '/api/health',
    ]);
});
