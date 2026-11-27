# Parte 5 - Ivan: Apache que pasa los archivos .php al contenedor php (PHP-FPM)
# La misma versión que en la parte 4
FROM httpd:2.4.69-alpine

# Activa el proxy hacia FastCGI, mueve la raíz web a /var/www/html (la misma ruta que
# en el contenedor php) y sirve index.php como página de inicio
RUN sed -i \
      -e '/LoadModule proxy_module/s/^#//' \
      -e '/LoadModule proxy_fcgi_module/s/^#//' \
      -e 's#/usr/local/apache2/htdocs#/var/www/html#g' \
      -e 's#DirectoryIndex index.html#DirectoryIndex index.php index.html#' \
      /usr/local/apache2/conf/httpd.conf \
 && echo "Include conf/extra/php-fpm.conf" >> /usr/local/apache2/conf/httpd.conf
COPY --chmod=644 apache/php-fpm.conf /usr/local/apache2/conf/extra/php-fpm.conf

# La app del profesor (index.php) y sus páginas estáticas (index.html, foto1.png y foto2.png), dentro
# de la imagen y no en un volumen. Apache sirve lo estático y busca aquí index.php para la página de
# inicio; los .php los ejecuta el contenedor php, que tiene su propia copia. Apache (usuario daemon) tiene que poder leerla
COPY app/ /var/www/html/
RUN chmod -R a+rX /var/www/html
