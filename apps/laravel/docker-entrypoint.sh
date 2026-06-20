#!/bin/bash
set -e

echo "[laravel] Esperando PostgreSQL en ${DB_HOST:-postgres}:${DB_PORT:-5432}..."
until php -r "
\$conn = @pg_connect('host=${DB_HOST:-postgres} port=${DB_PORT:-5432} dbname=${DB_DATABASE:-upeu_fidelidad} user=${DB_USERNAME:-fidelidad_user} password=${DB_PASSWORD:-fidelidad_pass_dev} connect_timeout=2');
exit(\$conn ? 0 : 1);
" 2>/dev/null; do
  sleep 2
  echo "[laravel] ...esperando postgres"
done
echo "[laravel] PostgreSQL disponible."

echo "[laravel] Esperando Redis en ${REDIS_HOST:-redis}:${REDIS_PORT:-6379}..."
until php -r "
\$r = new Redis();
try {
    \$r->connect('${REDIS_HOST:-redis}', ${REDIS_PORT:-6379}, 2);
    if ('${REDIS_PASSWORD:-}' !== '') { \$r->auth('${REDIS_PASSWORD:-}'); }
    \$r->ping();
    exit(0);
} catch (Throwable \$e) {
    exit(1);
}
" 2>/dev/null; do
  sleep 2
  echo "[laravel] ...esperando redis"
done
echo "[laravel] Redis disponible."

if [ ! -f /var/www/laravel/vendor/autoload.php ] || [ ! -f /var/www/laravel/vendor/laravel/framework/src/Illuminate/Foundation/Application.php ]; then
  echo "[laravel] vendor/ incompleto o no encontrado (probable bind mount/volumen de desarrollo)."
  echo "[laravel] Ejecutando composer install..."
  composer install --no-interaction --prefer-dist
  composer dump-autoload --optimize --no-dev --no-scripts
fi

mkdir -p storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache
chown -R www-data:www-data storage bootstrap/cache 2>/dev/null || true

if [ ! -f /var/www/laravel/.app_key_generated ] && [ -z "${APP_KEY}" ]; then
  echo "[laravel] Generando APP_KEY..."
  php artisan key:generate --force
  touch /var/www/laravel/.app_key_generated
fi

if [ "${LARAVEL_AUTO_MIGRATE:-true}" = "true" ]; then
  echo "[laravel] Ejecutando migraciones..."
  php artisan migrate --force
fi

if [ "${LARAVEL_AUTO_SEED:-true}" = "true" ] && [ "${APP_ENV:-local}" != "production" ]; then
  echo "[laravel] Ejecutando seeders (entorno no productivo)..."
  php artisan db:seed --force || echo "[laravel] Seed ya aplicado o falló de forma no crítica."
fi

php artisan config:clear
php artisan cache:clear

echo "[laravel] Listo. Iniciando: $@"
exec "$@"
