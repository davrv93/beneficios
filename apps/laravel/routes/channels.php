<?php

use Illuminate\Support\Facades\Broadcast;

// No se usa Laravel Echo/broadcasting nativo: el tiempo real corre por
// el servicio Node + Socket.IO (apps/socket). Este archivo se mantiene
// vacío por compatibilidad con BroadcastServiceProvider.
