# Parte 5 - Ivan: PHP-FPM con las extensiones de PostgreSQL y la app
FROM php:8.4.27-fpm-trixie

# pdo_pgsql (PDO, el que usa index.php) y pgsql (pg_connect): sirve para las dos formas de conectarse
RUN apt-get update \
 && apt-get install -y --no-install-recommends libpq-dev \
 && docker-php-ext-install pdo_pgsql pgsql \
 && rm -rf /var/lib/apt/lists/*

# La misma ruta que en Apache: Apache solo le pasa a PHP-FPM la ruta del archivo
# (/var/www/html/index.php), y PHP lo lee de su propio disco con el usuario www-data
COPY app/ /var/www/html/
RUN chmod -R a+rX /var/www/html
