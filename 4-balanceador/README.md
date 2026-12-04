# Parte 4 — Docker: balanceador nginx con Apache y nginx (1 punto)

**Estado:** hecha y comprobada en clase (pcciberA-09).

Un [`docker-compose.yml`](docker-compose.yml) arranca tres contenedores, cada uno construido con su `Dockerfile`. El contenedor `balanceador` (nginx) recibe las peticiones en el puerto 8000 del PC y las reparte por turnos entre `ivan1` (Apache) e `ivan2` (nginx). Los dos servidores web no se publican: solo se llega a ellos a través del balanceador.

```text
navegador ──> localhost:8000 ──> balanceador (nginx) ──┬──> ivan1 (Apache): "servidor apache"
                                                       └──> ivan2 (nginx):  "servidor nginx"
```

```text
4-balanceador/
├── docker-compose.yml     los tres servicios
├── apache/                ivan1: Dockerfile e index.html
├── nginx/                 ivan2: Dockerfile e index.html
└── balanceador/           Dockerfile y nginx.conf (el reparto)
```

## Índice

1. [Qué cumple](#1-qué-cumple)
2. [Requisitos](#2-requisitos)
3. [Levantar](#3-levantar)
4. [Comprobar](#4-comprobar)
5. [Parar y limpiar](#5-parar-y-limpiar)
6. [Decisiones](#6-decisiones)

## 1. Qué cumple

| Requisito del enunciado | Dónde |
| --- | --- |
| Un `docker-compose` y los `Dockerfile` necesarios para tres contenedores | [`docker-compose.yml`](docker-compose.yml), con los servicios `ivan1`, `ivan2` y `balanceador`, y un `Dockerfile` en cada carpeta |
| Balanceador basado en nginx, partiendo de su imagen, que reparte entre Apache y nginx | [`balanceador/Dockerfile`](balanceador/Dockerfile) (`FROM nginx:1.30.6-alpine`) sustituye la configuración por defecto por [`balanceador/nginx.conf`](balanceador/nginx.conf): un `upstream` con `ivan1` e `ivan2` y un `proxy_pass` hacia él |
| Contenedor `ivan1` con Apache y un `index.html` con el nombre y apellidos y el texto «servidor apache» | `container_name: ivan1`, [`apache/Dockerfile`](apache/Dockerfile) (`FROM httpd:2.4.69-alpine`) y [`apache/index.html`](apache/index.html), con «Ivan Gastineau Laine» y «servidor apache» |
| Contenedor `ivan2` con nginx y un `index.html` con el nombre y apellidos y el texto «servidor nginx» | `container_name: ivan2`, [`nginx/Dockerfile`](nginx/Dockerfile) (`FROM nginx:1.30.6-alpine`) y [`nginx/index.html`](nginx/index.html), con «Ivan Gastineau Laine» y «servidor nginx» |
| Navegador conectado al balanceador, viendo los accesos a los dos servidores | http://localhost:8000: cada recarga (F5) muestra el otro servidor. Ver [Comprobar](#4-comprobar) |

## 2. Requisitos

- Docker con Compose v2, la orden `docker compose` (con espacio), versión 2.17 o posterior: el `restart: true` de `depends_on` no existe en versiones anteriores. Probado en clase con Docker 29.5.2 y Compose 5.1.4. En casa, Docker Desktop con la integración en WSL activada.
- BuildKit, que es el constructor por defecto desde Docker 23 y el de Docker Desktop: lo necesita `COPY --chmod`.
- El puerto 8000 del PC libre: `ss -ltn | grep :8000` no tiene que sacar nada.
- En clase, una sesión de Docker Hub (`docker login`), porque toda el aula sale por la misma IP y Docker Hub limita las descargas sin sesión. Mejor con un *Personal Access Token* de solo lectura que con la contraseña, y `docker logout` al terminar. La sesión queda en `~/.docker/config.json`, fuera del repositorio.
- Unos 200 MB de disco para las imágenes y menos de 50 MB de RAM con los tres contenedores en marcha.
- No depende de los permisos de los archivos en el PC (la `umask 027` del aula): `COPY --chmod=644` los fija dentro de la imagen.

## 3. Levantar

Todos los comandos se lanzan **dentro de la carpeta `4-balanceador`**, que es donde está el `docker-compose.yml`.

```bash
cd 4-balanceador
docker login                     # en clase, una vez por PC: pide el usuario y el token de Docker Hub
docker compose up -d             # construye las tres imágenes si no existen y arranca los contenedores
docker compose ps                # tres contenedores "Up"; solo balanceador publica 0.0.0.0:8000->80
```

- Es igual en casa (WSL con Docker Desktop) y en clase. En pcciberA-09 Docker funciona sin `sudo` (el usuario está en el grupo `docker`). En un PC donde haga falta: `sudo docker compose up -d --build`.
- Si el PC solo tiene `docker-compose`, con guion, sirve si es la v2 (`docker-compose version` dice 2.17 o más): `docker-compose up -d --build`. La v1 (1.x) no entiende el `restart:` de `depends_on`.
- La primera vez descarga `httpd:2.4.69-alpine` y `nginx:1.30.6-alpine`; las siguientes, todo sale de la caché y tarda segundos. Comprobado en casa el 04/12/2026 desde cero (borradas las imágenes con `docker compose down --rmi local`): un `docker compose up -d` las construyó y arrancó los tres en 91 segundos.
- Nada más arrancar, espera un segundo antes de probar: nginx tarda un instante en escuchar y las primeras peticiones pueden salir vacías.
- Si cambias una página, vuelve a lanzar `docker compose up -d --build` **sin nombrar ningún servicio**: así Compose recrea el contenedor que ha cambiado y reinicia también el balanceador (ver [Decisiones](#6-decisiones)).

## 4. Comprobar

**En el navegador:** http://localhost:8000. Sale una de las dos páginas; al pulsar F5 sale la otra, y así sucesivamente.

| Servidor | Contenedor | Fondo | Texto |
| --- | --- | --- | --- |
| Apache | `ivan1` | rojizo | «Ivan Gastineau Laine» y «servidor apache» |
| nginx | `ivan2` | azulado | «Ivan Gastineau Laine» y «servidor nginx» |

**Desde la terminal**, cuatro peticiones seguidas, cada una por una conexión nueva:

```bash
for i in 1 2 3 4; do curl -s http://localhost:8000 | grep -o "<h2>.*</h2>"; done
```

Salida en clase (30/10/2026):

```text
<h2>servidor apache</h2>
<h2>servidor nginx</h2>
<h2>servidor apache</h2>
<h2>servidor nginx</h2>
```

**Qué servidor ha respondido:** el balanceador añade la cabecera `X-Servidor` con la dirección del contenedor que atendió la petición. Se compara con la IP de cada uno:

```bash
for i in 1 2; do curl -sI http://localhost:8000 | grep -i x-servidor; done
docker inspect -f '{{.Name}} {{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' ivan1 ivan2
```

En clase: `X-Servidor: 172.18.0.2:80` y luego `X-Servidor: 172.18.0.3:80`, que son `/ivan1 172.18.0.2` y `/ivan2 172.18.0.3`. En otro PC las IP pueden ser otras; lo que importa es que alternen.

**Los servidores web no se publican:** en `docker compose ps`, `ivan1` e `ivan2` muestran solo `80/tcp`, sin `0.0.0.0:…->`. Desde el PC solo se entra por el balanceador.

**Capturas:** el navegador en http://localhost:8000 con cada una de las dos páginas (antes y después de F5), con la URL visible, y la terminal con el bucle de `curl`.

## 5. Parar y limpiar

```bash
docker compose down              # para y borra los tres contenedores y su red; las imágenes se quedan
docker compose down --rmi local  # lo mismo y, además, borra las tres imágenes construidas
```

No hay volúmenes ni datos que conservar: las páginas van dentro de las imágenes. Con las imágenes en el PC, el siguiente `docker compose up -d --build` no descarga nada.

## 6. Decisiones

- **Puerto 8000:** el enunciado no lo fija. El 8080 y el 9090 los usan las VMs de Vagrant de la [parte 1](../1-vagrant/README.md), y el 80 necesita privilegios y a veces lo ocupa el propio sistema.
- **Versiones fijadas,** sin `latest` ni `stable`: `httpd:2.4.69-alpine` y `nginx:1.30.6-alpine`, las últimas el 30/10/2026 (la de nginx, de la rama estable). Así el PC de la revisión construye lo mismo que se probó. Las variantes `alpine` ocupan unos 60 MB cada una.
- **Nombres en minúsculas:** el enunciado pide `XXXXX1` y `XXXXX2`; como en el resto del proyecto, son `ivan1` e `ivan2`. Los servicios se llaman igual que los contenedores, y con esos nombres los encuentra el balanceador por el DNS interno de Docker.
- **`zone servidores_web 64k;` en el `upstream`:** es lo único que no estaba previsto, y salió en la prueba en clase. nginx arranca un proceso *worker* por CPU (24 en pcciberA-09) y cada uno lleva su propia cuenta de turnos, que empieza siempre por el primer servidor. Como cada petición nueva la atiende un worker distinto, respondía siempre `ivan1`. Por una misma conexión sí alternaba. La zona guarda el estado del grupo en memoria compartida, y los 24 workers comparten un único turno.
- **`/favicon.ico` responde 204 en el propio balanceador:** el navegador pide el icono en cada recarga. Si llegara a los servidores gastaría un turno, y al pulsar F5 se vería siempre la misma página.
- **`Cache-Control: no-store`:** para que el navegador no muestre una copia guardada y pida la página al balanceador en cada recarga.
- **Cabecera `X-Servidor` con `$upstream_addr`:** demuestra desde la terminal qué contenedor ha respondido, sin depender del contenido de la página.
- **`COPY --chmod=644`:** Apache (usuario `daemon`) y nginx (usuario `nginx`) leen las páginas sin ser root. Si un archivo llegara a la imagen sin lectura para otros, como pasa en el aula con la `umask 027`, darían 403. Con `--chmod` los permisos quedan fijados dentro de la imagen, sean cuales sean los del PC.
- **`depends_on` con `restart: true`:** nginx busca las IP de `ivan1` e `ivan2` una sola vez, al arrancar. Si aún no existen, no arranca, y por eso van antes. Si se recrean y cambian de IP, el balanceador seguiría usando las antiguas: con `restart: true`, Compose reinicia el balanceador cuando un `docker compose up` de todo el proyecto recrea uno de ellos. Comprobado en clase: construida una imagen nueva de `ivan1`, `up -d` paró el balanceador, recreó `ivan1` y lo volvió a arrancar. Con `docker compose up -d ivan1`, nombrando solo ese servicio, el balanceador no se reinicia.
- **Sin la línea `version:`** en el `docker-compose.yml`: Compose v2 la considera obsoleta y solo genera un aviso.

[Volver al índice](../README.md)
