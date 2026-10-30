# Parte 4 - Ivan: contenedor ivan1, servidor web Apache
# Versión fijada (no latest), para que en casa y en clase se construya lo mismo
FROM httpd:2.4.69-alpine

# Apache lee la página con su usuario (daemon), no con root: --chmod=644 la deja
# legible aunque en el PC le falte el permiso de lectura para otros (umask 027 en clase)
COPY --chmod=644 index.html /usr/local/apache2/htdocs/index.html
