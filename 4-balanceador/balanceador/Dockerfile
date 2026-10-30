# Parte 4 - Ivan: balanceador de carga, partiendo de la imagen oficial de nginx
FROM nginx:1.30.6-alpine

# Sustituye el sitio por defecto (la página de bienvenida de nginx) por el balanceador
COPY --chmod=644 nginx.conf /etc/nginx/conf.d/default.conf
