<?php

namespace Database\Seeders;

use App\Models\BilleteraPuntos;
use App\Models\NivelFidelidad;
use App\Models\UsuarioFidelidad;
use App\Models\UsuarioNivel;
use Illuminate\Database\Seeder;

/**
 * Espejo local de los usuarios sembrados en Django
 * (apps/django-oauth/.../seed_upeu_users.py). El oauth_sub aquí es un
 * placeholder estable basado en el username; cuando el usuario haga
 * login real, OAuthIntrospectionService::resolveLocalUser actualizará
 * el oauth_sub con el "sub" real devuelto por Django (id numérico).
 * Esto permite tener datos demo navegables ANTES del primer login.
 */
class UsuarioFidelidadSeeder extends Seeder
{
    public function run()
    {
        $usuarios = [
            ['oauth_sub' => 'seed-jperez', 'codigo_upeu' => '2021100123', 'username' => 'jperez', 'email' => 'jperez@upeu.edu.pe', 'nombres' => 'Juan', 'apellidos' => 'Pérez Quispe', 'tipo_usuario' => 'estudiante', 'sede' => 'Lima', 'programa_academico' => 'Ingeniería de Sistemas', 'es_admin_fidelidad' => false],
            ['oauth_sub' => 'seed-mgarcia', 'codigo_upeu' => '2020087654', 'username' => 'mgarcia', 'email' => 'mgarcia@upeu.edu.pe', 'nombres' => 'María', 'apellidos' => 'García Mamani', 'tipo_usuario' => 'estudiante', 'sede' => 'Lima', 'programa_academico' => 'Administración y Negocios Internacionales', 'es_admin_fidelidad' => false],
            ['oauth_sub' => 'seed-lrodriguez', 'codigo_upeu' => '2019054321', 'username' => 'lrodriguez', 'email' => 'lrodriguez@upeu.edu.pe', 'nombres' => 'Luis', 'apellidos' => 'Rodríguez Huanca', 'tipo_usuario' => 'egresado', 'sede' => 'Juliaca', 'programa_academico' => 'Contabilidad', 'es_admin_fidelidad' => false],
            ['oauth_sub' => 'seed-acondori', 'codigo_upeu' => 'C-00456', 'username' => 'acondori', 'email' => 'acondori@upeu.edu.pe', 'nombres' => 'Ana', 'apellidos' => 'Condori Flores', 'tipo_usuario' => 'colaborador', 'sede' => 'Lima', 'programa_academico' => '', 'es_admin_fidelidad' => false],
            ['oauth_sub' => 'seed-admin-fidelidad', 'codigo_upeu' => 'C-00001', 'username' => 'admin_fidelidad', 'email' => 'admin.fidelidad@upeu.edu.pe', 'nombres' => 'Administrador', 'apellidos' => 'Fidelidad UPeU', 'tipo_usuario' => 'colaborador', 'sede' => 'Lima', 'programa_academico' => '', 'es_admin_fidelidad' => true],
        ];

        $nivelPlata = NivelFidelidad::where('slug', 'plata')->first();
        $nivelOro = NivelFidelidad::where('slug', 'oro')->first();

        foreach ($usuarios as $i => $datos) {
            $usuario = UsuarioFidelidad::updateOrCreate(['codigo_upeu' => $datos['codigo_upeu']], $datos);

            BilleteraPuntos::firstOrCreate(['usuario_id' => $usuario->id], [
                'saldo_actual' => 0, 'puntos_acumulados_total' => 0,
                'puntos_canjeados_total' => 0, 'puntos_expirados_total' => 0,
            ]);

            // Primer usuario demo arranca en Oro para mostrar la gamificación con datos.
            $nivelInicial = $i === 0 ? $nivelOro : $nivelPlata;

            UsuarioNivel::firstOrCreate(['usuario_id' => $usuario->id], [
                'nivel_id' => $nivelInicial?->id,
                'puntos_ventana_anual' => $i === 0 ? 3500 : 0,
                'periodo_inicio' => now()->startOfYear(),
                'periodo_fin' => now()->startOfYear()->addYear(),
            ]);
        }
    }
}
