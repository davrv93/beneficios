<?php

namespace App\Console\Commands;

use App\Models\SegmentoUsuario;
use App\Models\UsuarioFidelidad;
use Illuminate\Console\Command;

class DetectarSegmentosInactivos extends Command
{
    protected $signature = 'fidelidad:detectar-inactivos';
    protected $description = 'Recalcula los segmentos dinámicos (criterio es_dinamico=true) según su criterio_json.';

    public function handle()
    {
        $segmentos = SegmentoUsuario::where('es_dinamico', true)->where('activo', true)->get();
        $totalActualizados = 0;

        foreach ($segmentos as $segmento) {
            $criterio = $segmento->criterio_json ?? [];
            $query = UsuarioFidelidad::query();

            if (isset($criterio['inactividad_dias'])) {
                $query->where(function ($q) use ($criterio) {
                    $q->where('ultimo_acceso', '<', now()->subDays($criterio['inactividad_dias']))
                      ->orWhereNull('ultimo_acceso');
                });
            }
            if (isset($criterio['tipo_usuario'])) {
                $query->where('tipo_usuario', $criterio['tipo_usuario']);
            }
            if (isset($criterio['sede'])) {
                $query->where('sede', $criterio['sede']);
            }

            $usuarioIds = $query->pluck('id');
            $segmento->usuarios()->sync($usuarioIds);
            $totalActualizados++;

            $this->info("Segmento '{$segmento->nombre}': {$usuarioIds->count()} usuario(s).");
        }

        $this->info("Total de segmentos dinámicos recalculados: {$totalActualizados}");
        return self::SUCCESS;
    }
}
