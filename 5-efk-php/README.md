# Parte 5 — Docker: siete contenedores (2 puntos)

**Estado:** pendiente.

## Qué pide el enunciado

Un `docker-compose.yml` y los `Dockerfile` necesarios para arrancar siete contenedores:

1. **PostgreSQL**: clave `clave1` para `root`, base de datos `ivan`, datos en el volumen local `$HOME/datos-postgressql` y un script que crea la base de datos, montado en `/docker-entrypoint-initdb.d/`.
2. **Adminer**, conectado a PostgreSQL, en el puerto 9091.
3. **Apache** en el puerto 9092: pasa todos los archivos PHP al contenedor de PHP y envía todos sus logs a Fluentd.
4. **PHP**, sin acceso público, con las variables de entorno necesarias para conectarse a PostgreSQL y la aplicación de ejemplo del profesor.
5. **Fluentd**: recibe los logs de Apache y los envía a Elasticsearch.
6. **Elasticsearch**.
7. **Kibana** en el puerto 5601, conectado a Elasticsearch.

Este README se completará al terminar la parte con seis apartados: qué cumple, requisitos, levantar, comprobar, parar y limpiar, y decisiones.

[Volver al índice](../README.md)
