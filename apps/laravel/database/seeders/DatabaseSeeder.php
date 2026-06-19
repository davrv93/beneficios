<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    public function run()
    {
        $this->call([
            NivelFidelidadSeeder::class,
            CategoriaBeneficioSeeder::class,
            MarcaSeeder::class,
            TiendaFisicaSeeder::class,
            ReglaAcumulacionSeeder::class,
            UsuarioFidelidadSeeder::class,
            BeneficioSeeder::class,
            VoucherDigitalSeeder::class,
            MisionSeeder::class,
            AccionPuntosSeeder::class,
            RecompensaUniversidadSeeder::class,
            SegmentoUsuarioSeeder::class,
            TransaccionDemoSeeder::class,
        ]);
    }
}
