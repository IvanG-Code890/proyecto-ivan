# Parte 4 - Ivan: contenedor ivan2, servidor web nginx
FROM nginx:1.30.6-alpine

# Los workers de nginx leen la página con el usuario nginx, no con root
COPY --chmod=644 index.html /usr/share/nginx/html/index.html
