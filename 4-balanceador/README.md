# Parte 4 — Docker: balanceador nginx con Apache y nginx (1 punto)

**Estado:** pendiente.

## Qué pide el enunciado

Un `docker-compose.yml` y los `Dockerfile` necesarios para arrancar tres contenedores:

- Un balanceador de carga basado en la imagen de nginx que reparte las peticiones entre los dos servidores siguientes.
- `ivan1`: servidor web Apache con un `index.html` propio en el que se ven el nombre y apellidos del autor y el texto "servidor apache".
- `ivan2`: servidor web nginx con un `index.html` propio en el que se ven el nombre y apellidos del autor y el texto "servidor nginx".

Este README se completará al terminar la parte con seis apartados: qué cumple, requisitos, levantar, comprobar, parar y limpiar, y decisiones.

[Volver al índice](../README.md)
