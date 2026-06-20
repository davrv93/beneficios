ARG PHP_VERSION=8.4
FROM php:${PHP_VERSION}-fpm-alpine

ENV TZ=America/Lima \
    COMPOSER_ALLOW_SUPERUSER=1 \
    COMPOSER_NO_INTERACTION=1

WORKDIR /var/www/laravel

# ── Dependencias del sistema ───────────────────────────────────────
RUN apk add --no-cache \
        nginx \
        supervisor \
        bash \
        git \
        curl \
        unzip \
        postgresql-dev \
        libzip-dev \
        libpng-dev \
        oniguruma-dev \
        libxml2-dev \
        freetype-dev \
        libjpeg-turbo-dev \
    && apk add --no-cache --virtual .build-deps $PHPIZE_DEPS \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j$(nproc) \
        pdo \
        pdo_pgsql \
        pgsql \
        zip \
        gd \
        mbstring \
        xml \
        bcmath \
        opcache \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && apk del .build-deps

# ── Composer (binario desde imagen oficial) ───────────────────────
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# ── Instalar dependencias PHP ─────────────────────────────────────
# Copiamos solo composer.json primero para aprovechar el cache de capas:
# si no cambia composer.json, Docker reutiliza esta capa sin reinstalar.
COPY composer.json ./

# --no-scripts: omite los post-install scripts de Laravel (package:discover,
# key:generate, etc.) que requieren una app ya inicializada y fallarían aquí.
# --no-autoloader: no genera el autoloader todavía (lo haremos después de
# copiar el código completo).
#: acepta que estamos en PHP 7.4 aunque el build
# pueda correr bajo otra versión de PHP temporalmente durante la resolución.
# SIN || true: si falla, el build falla ruidosamente — no silenciosamente.
RUN composer install \
        --no-dev \
        --no-scripts \
        --no-autoloader \
        --prefer-dist

# ── Copiar código fuente y regenerar autoloader ───────────────────
COPY . .

# Ahora sí generamos el autoloader optimizado con el código completo.
# --no-scripts sigue necesario para evitar package:discover en build time.
RUN composer dump-autoload \
        --optimize \
        --no-dev \
        --no-scripts

# ── Carpetas y permisos ───────────────────────────────────────────
RUN mkdir -p \
        storage/framework/cache/data \
        storage/framework/sessions \
        storage/framework/testing \
        storage/framework/views \
        storage/logs \
        bootstrap/cache \
        /var/log/php-fpm \
    && chown -R www-data:www-data /var/www/laravel \
    && chmod -R 775 storage bootstrap/cache

# ── Configuración nginx + php-fpm + supervisor ────────────────────
RUN mkdir -p /etc/nginx/http.d /run/nginx
COPY docker/nginx-laravel.conf /etc/nginx/http.d/default.conf
COPY docker/php-fpm.conf       /usr/local/etc/php-fpm.d/zz-fidelidad.conf
COPY docker/supervisord.conf   /etc/supervisord.conf
COPY docker-entrypoint.sh      /usr/local/bin/docker-entrypoint.sh
RUN chmod +x /usr/local/bin/docker-entrypoint.sh

EXPOSE 80

ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["supervisord", "-c", "/etc/supervisord.conf", "-n"]
