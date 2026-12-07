# Parte 5 — Docker: siete contenedores (2 puntos)

**Estado:** hecha y comprobada en clase (pcciberA-09). Desde el 27/11/2026, con la aplicación y las páginas estáticas de ejemplo del profesor. El 07/12/2026, con el 9200 abierto en `127.0.0.1` y un identificador para cada línea de log, comprobada en casa desde cero (`down -v --rmi local` y `up -d`, 2 min 44 s): http://localhost:9200/_cat/indices?v responde y los 8 documentos de `apache-*` son las 8 líneas de Apache.

Un [`docker-compose.yml`](docker-compose.yml) arranca siete contenedores, que forman dos circuitos:

- **La aplicación:** Apache recibe las peticiones en el puerto 9092. Sirve él mismo las páginas estáticas (`index.html` y las fotos) y pasa los archivos `.php` a PHP-FPM, que lee la tabla `Productos` de PostgreSQL. Adminer, en el 9091, administra la misma base de datos.
- **Los logs:** Docker envía todo lo que escribe Apache a Fluentd, Fluentd lo guarda en Elasticsearch y Kibana, en el 5601, lo enseña.

```text
navegador ──> :9092 apache ──(.php)──> php:9000 ──> postgres:5432 <── adminer <── :9091 navegador
                 │
                 └─ logs (driver fluentd de Docker) ──> 127.0.0.1:24224 fluentd ──> elasticsearch:9200 <── kibana <── :5601 navegador
```

Desde el PC solo se publican Adminer (9091), Apache (9092) y Kibana (5601), y en `127.0.0.1`, solo para el propio PC, Fluentd (24224, para el Docker del PC) y Elasticsearch (9200, para comprobar sus índices, como dice el enunciado). PHP y PostgreSQL quedan dentro de la red interna de Docker.

```text
5-efk-php/
├── docker-compose.yml     los siete servicios
├── Productos.sql          crea la tabla Productos (el script del ejemplo del profesor)
├── app/                   el ejemplo del profesor: index.php (la tabla Productos, con fotos)
│                          y las páginas estáticas index.html, foto1.png y foto2.png
├── apache/                Dockerfile y php-fpm.conf (pasa los .php a PHP-FPM)
├── php/                   Dockerfile (PHP-FPM con las extensiones de PostgreSQL)
└── fluentd/               Dockerfile (plugin de Elasticsearch) y fluent.conf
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
| Un `docker-compose` y los `Dockerfile` necesarios para siete contenedores | [`docker-compose.yml`](docker-compose.yml) y un `Dockerfile` para Apache, PHP y Fluentd. PostgreSQL, Adminer, Elasticsearch y Kibana usan la imagen oficial tal cual |
| **1. PostgreSQL** con la clave `clave1` para `root` y la base de datos `ivan` | Servicio `postgres`: `POSTGRES_USER: root`, `POSTGRES_PASSWORD: clave1` y `POSTGRES_DB: ivan` |
| … con un volumen local en `$HOME/datos-postgressql` | `${HOME}/datos-postgressql:/var/lib/postgresql/data` |
| … y un volumen para crear la base de datos | `./Productos.sql:/docker-entrypoint-initdb.d/Productos.sql`. [`Productos.sql`](Productos.sql) es el script del ejemplo del profesor: crea la tabla `Productos` en la base `ivan` |
| **2. Adminer**, conectado a PostgreSQL, en el puerto 9091 | Servicio `adminer`: `9091:8080` y `ADMINER_DEFAULT_SERVER: postgres` |
| **3. Apache** en el puerto 9092, que pasa al contenedor PHP todos los archivos PHP | Servicio `apache`: `9092:80`. [`apache/php-fpm.conf`](apache/php-fpm.conf) manda cada `.php` a `proxy:fcgi://php:9000` |
| … con las páginas estáticas de ejemplo, sin volúmenes | [`app/index.html`](app/index.html), [`app/foto1.png`](app/foto1.png) y [`app/foto2.png`](app/foto2.png), del ejemplo del profesor, copiadas dentro de la imagen por [`apache/Dockerfile`](apache/Dockerfile) (`COPY app/`). Apache las sirve sin pasar por PHP |
| … y envía todos sus logs a Fluentd | `logging: driver: fluentd` en el servicio `apache`: los dos canales, el de accesos (`stdout`) y el de errores (`stderr`) |
| **4. PHP** con las variables de entorno para PostgreSQL y sin acceso público | Servicio `php`: `BBDD_CADENA_CONEXION`, `BBDD_USUARIO` y `BBDD_CLAVE`, las que lee la aplicación. No tiene `ports:` |
| … con la aplicación de ejemplo montada | [`app/index.php`](app/index.php), la del profesor, copiada dentro de la imagen por [`php/Dockerfile`](php/Dockerfile). Ver [Decisiones](#6-decisiones) |
| **5. Fluentd**: recibe los logs de Apache y los envía a Elasticsearch | Servicio `fluentd`: [`fluentd/fluent.conf`](fluentd/fluent.conf) escucha en el 24224 y guarda en `elasticsearch:9200`, en los índices `apache-AAAAMMDD`. Se usa la opción `logging`, que admite el enunciado |
| **6. Elasticsearch** | Servicio `elasticsearch`: un solo nodo, con los datos en el volumen `esdatos` |
| … y, según la NOTA del enunciado, el puerto 9200 expuesto para ver los índices en http://localhost:9200/_cat/indices?v | `127.0.0.1:9200:9200`: solo desde el propio PC. Ver [Comprobar](#4-comprobar), punto 4 |
| **7. Kibana** en el puerto 5601, conectado a Elasticsearch | Servicio `kibana`: `5601:5601` y `ELASTICSEARCH_HOSTS: http://elasticsearch:9200` |
| La app PHP con la tabla de productos y Kibana con los logs de Apache, en el navegador | http://localhost:9092 y http://localhost:5601, con el *data view* `apache-*`. Ver [Comprobar](#4-comprobar) |

## 2. Requisitos

- Docker con Compose v2, la orden `docker compose` (con espacio). Probado en clase con Docker 29.5.2 y Compose 5.1.4. En casa, Docker Desktop con la integración en WSL activada, y los comandos lanzados desde Ubuntu (WSL), donde existe `$HOME`.
- BuildKit, el constructor por defecto desde Docker 23 y el de Docker Desktop: lo necesita `COPY --chmod`.
- Libres los puertos 9091, 9092 y 5601, y el 9200 y el 24224 en `127.0.0.1`: `ss -ltn | grep -E ':(9091|9092|5601|9200|24224) '` no tiene que sacar nada.
- En clase, una sesión de Docker Hub (`docker login`), porque toda el aula sale por la misma IP y Docker Hub limita las descargas sin sesión. Mejor con un *Personal Access Token* de solo lectura que con la contraseña. La sesión queda en `~/.docker/config.json`, fuera del repositorio: haz `docker logout` al terminar. Elasticsearch y Kibana vienen de `docker.elastic.co`, que no tiene ese límite.
- Unos 4,5 GB de disco para las imágenes: Elasticsearch y Kibana ocupan 1,4 GB cada una, PHP 0,5 GB y PostgreSQL 0,45 GB. La primera descarga tarda unos minutos.
- Unos 3,5 GB de RAM: en clase, con los siete en marcha, 3,3 GB. Casi todo es de Elasticsearch (1,8 GB) y Kibana (1,4 GB).
- `Productos.sql` tiene que ser legible para todos (`-rw-r--r--`): PostgreSQL lo lee con su usuario, no con root. En clase lo arregla la ACL del paso 1 de «Antes de empezar en clase», en el [README principal](../README.md). En otro PC: `chmod a+r Productos.sql`. Los archivos que van dentro de las imágenes no dependen de esto, porque los Dockerfile fijan sus permisos.
- No hace falta cambiar `vm.max_map_count`, ni nada que pida `sudo`. Ver [Decisiones](#6-decisiones).

## 3. Levantar

Todos los comandos se lanzan **dentro de la carpeta `5-efk-php`**, que es donde está el `docker-compose.yml`.

```bash
cd 5-efk-php
docker login                     # en clase, una vez por PC: pide el usuario y el token de Docker Hub
docker compose up -d             # construye apache, php y fluentd si no existen, y arranca los siete
docker compose ps                # siete "Up"; postgres, elasticsearch y fluentd, además, "(healthy)"
```

- `~/datos-postgressql` (con dos «s», como en el enunciado) la crea Docker si no existe. Comprobado en casa el 04/12/2026, borrándolo todo: un solo `docker compose up -d` construyó las tres imágenes, creó la carpeta, ejecutó `Productos.sql` y dejó los siete en marcha en 3 minutos.
- Si se cambia la app o un Dockerfile, `docker compose up -d --build` vuelve a construir las imágenes.

- Compose arranca los servicios en orden: postgres antes que php; Elasticsearch antes que Fluentd y Kibana; Fluentd antes que Apache. Espera a que cada uno esté sano (`healthy`) antes de arrancar el siguiente. En clase, con las imágenes ya descargadas, `up -d` tarda menos de un minuto.
- Kibana tarda un minuto más en abrir su web. Hasta entonces, http://localhost:5601 responde «Kibana server is not ready yet».
- Es igual en casa (WSL con Docker Desktop) y en clase. En pcciberA-09 Docker funciona sin `sudo`, porque el usuario está en el grupo `docker`. En un PC donde haga falta `sudo docker compose up -d --build`, ojo: con `sudo`, `$HOME` puede ser `/root`, y la carpeta de datos acabaría en `/root/datos-postgressql`.
- Si el PC solo tiene `docker-compose`, con guion, sirve si es la v2 (`docker-compose version` dice 2.x): `docker-compose up -d --build`.
- `Productos.sql` solo se ejecuta la primera vez, con `~/datos-postgressql` vacía. Las siguientes, el log de postgres dice `Skipping initialization` y la tabla sigue como estaba.
- Si `~/datos-postgressql` viene de una versión anterior de esta parte (hasta el 27/11/2026, la tabla tenía `tipo` en lugar de `foto`), la app no encuentra la columna `foto`: salen avisos de PHP (`Undefined property … $foto`) y las imágenes rotas. Hay que borrar la carpeta antes de levantar: `sudo rm -rf ~/datos-postgressql` (ver [Parar y limpiar](#5-parar-y-limpiar)).

## 4. Comprobar

**1. La aplicación:** http://localhost:9092. Sale «PRODUCTOS DISPONIBLES», «Ivan Gastineau Laine» y la tabla Productos: cada fila con su foto, su nombre y su descripción.

```bash
curl -s http://localhost:9092/ | grep -oE "<img src='[^']*'></td><td>[^<]*</td><td>[^<]*" | sed -E "s#<img src='([^']*)'></td><td>([^<]*)</td><td>#\1 | \2 | #"
```

Salida en clase (27/11/2026):

```text
foto1.png | Ordenador ASUS | Portátil ligero y muy recomendable
foto2.png | Ordenador MSI | Portatil alta gama
```

Ha pasado por Apache → PHP → PostgreSQL, y las fotos las sirve Apache.

**1b. Las páginas estáticas:** http://localhost:9092/index.html («HOLA» y el nombre del autor), http://localhost:9092/foto1.png y http://localhost:9092/foto2.png.

```bash
curl -s http://localhost:9092/index.html | grep -E 'HOLA|Ivan'
curl -s -o /dev/null -w '%{http_code} %{content_type} %{size_download}\n' http://localhost:9092/foto1.png    # 200 image/png 34779
```

**2. Adminer:** http://localhost:9091, con estos datos:

| Campo | Valor |
| --- | --- |
| Sistema | PostgreSQL |
| Servidor | `postgres` (ya sale relleno) |
| Usuario | `root` |
| Contraseña | `clave1` |
| Base de datos | `ivan` |

Entra en `?pgsql=postgres&username=root&db=ivan&ns=public`, y en la lista de tablas está `productos`.

**3. PHP sin acceso público:** en `docker compose ps`, `php` muestra solo `9000/tcp`, sin `0.0.0.0:…->`. Desde el PC, `curl http://localhost:9000` no conecta.

**4. Los logs llegan a Elasticsearch:** recarga la página del 9092 unas cuantas veces y abre en el navegador http://localhost:9200/_cat/indices?v, como dice el enunciado. Desde la terminal:

```bash
curl -s "localhost:9200/_cat/indices/apache-*?v&h=index,docs.count"
curl -s "localhost:9200/apache-*/_search?size=2&sort=@timestamp:desc&_source=@timestamp,source,log"
docker compose logs --no-log-prefix apache | wc -l     # las líneas que ha escrito Apache
```

Sale un índice por día (`apache-20261104`) con un documento por línea de log: los accesos (`"source":"stdout"`, como `"GET / HTTP/1.1" 200 794`) y los mensajes de Apache (`"source":"stderr"`, como `AH00489: Apache/2.4.69 (Unix) configured -- resuming normal operations`). Ni una de más ni una de menos: si todo se ha levantado desde cero (`down -v` y `up -d`), `docs.count` es igual al número de líneas de Apache (después de un `down` sin `-v`, los documentos de antes siguen en Elasticsearch y salen más). Mientras se depura, `docker compose logs fluentd` enseña cada línea que llega.

**5. Kibana:** http://localhost:5601.

1. Menú (☰) → **Discover** → **Create data view**.
2. Nombre: `Logs de Apache`. *Index pattern*: `apache-*` (el patrón `*` del enunciado también vale: en este Elasticsearch solo coincide con los índices de Apache). *Timestamp field*: `@timestamp`.
3. **Save data view to Kibana**. Salen las líneas de log de Apache, con los campos `log`, `source`, `container_name` y `@timestamp`. Si no sale nada, amplía el rango de tiempo, arriba a la derecha (por ejemplo, *Last 24 hours*).

Lo mismo, sin el navegador, con la API de Kibana:

```bash
curl -s -X POST http://localhost:5601/api/data_views/data_view -H 'kbn-xsrf: true' -H 'Content-Type: application/json' \
  -d '{"data_view":{"title":"apache-*","name":"Logs de Apache","timeFieldName":"@timestamp"}}'
```

El *data view* se guarda en Elasticsearch, en el volumen `esdatos`: sigue ahí después de un `docker compose down`.

**6. Persistencia:**

```bash
docker compose down && docker compose up -d
```

La tabla sigue en http://localhost:9092, con sus dos filas, y los logs anteriores siguen en Elasticsearch. Los datos de PostgreSQL están en `~/datos-postgressql`: la carpeta pasa a ser del usuario `postgres` del contenedor (UID 999), con permisos 700. Por eso, para ver lo que hay dentro, hace falta `sudo ls ~/datos-postgressql`.

**Capturas:** el profesor no las pide. Si hicieran falta: el navegador en http://localhost:9092 con la tabla, y Kibana → Discover con el *data view* `apache-*` y las líneas de log, las dos con la URL visible.

## 5. Parar y limpiar

```bash
docker compose down              # para y borra los siete contenedores y su red; los datos se quedan
docker compose down -v           # además, borra el volumen esdatos: los logs y el data view de Kibana
docker compose down --rmi local  # además, borra las tres imágenes construidas (apache, php y fluentd)
sudo rm -rf ~/datos-postgressql  # borra la base de datos; el siguiente "up" vuelve a ejecutar Productos.sql
```

- `~/datos-postgressql` no la borra ningún `docker compose down`: es una carpeta del PC, no un volumen de Docker. Hace falta `sudo`, porque es del usuario `postgres` del contenedor (UID 999).
- Si `Productos.sql` falla la primera vez, la base de datos queda creada sin la tabla y el script ya no se repite. Para volver a intentarlo hay que borrar la carpeta con el último comando.

## 6. Decisiones

- **La aplicación y las páginas estáticas, las del ejemplo del profesor** (carpeta de tareas de Docker, `ejemploPHPNginxPostgres/miweb`): `index.php`, `index.html`, `foto1.png` y `foto2.png`, más su `Productos.sql`. Solo se ha cambiado el título de las dos páginas y se ha añadido una línea con el nombre del autor; el resto está tal cual, también los nombres de las fotos (son JPEG, aunque acaben en `.png`; los navegadores las muestran igual). Hasta el 27/11/2026 esta parte usaba un `index.php` propio, porque el ejemplo no estaba localizado.
- **Versiones fijadas,** sin `latest`, consultadas el 04/11/2026:

  | Imagen | Versión | Motivo |
  | --- | --- | --- |
  | `postgres` | `17.9-trixie` | La última de la 17. Desde la 18, la imagen guarda los datos en otra ruta y el montaje en `/var/lib/postgresql/data` deja de servir |
  | `adminer` | `5.5.1` | La última |
  | `php` | `8.4.27-fpm-trixie` | La última 8.4, con FPM |
  | `httpd` | `2.4.69-alpine` | La misma que en la [parte 4](../4-balanceador/README.md) |
  | `fluent/fluentd` | `v1.20.1-debian-1.0` | La última v1, en Debian |
  | Elasticsearch y Kibana | `8.19.24` | La última 8.x. Hay versiones 9, pero el plugin de Fluentd está probado con la 8 |

- **Las gemas de Fluentd:** `elasticsearch` 8.19.3 y `fluent-plugin-elasticsearch` 5.4.3, el de la documentación oficial de Fluentd. La gema `elasticsearch` tiene que ser de la misma versión mayor que el servidor (8). Se instala primero, y el plugin con `--conservative`, para que no instale además la 9, la última. Comprobado en la imagen con `gem list`: solo está la 8.19.3.
- **`userns_mode: host` en `postgres`:** el Docker del aula usa *userns-remap*, y el root de los contenedores no es root en el PC. Sin esta línea, postgres no puede adueñarse de `~/datos-postgressql` y no arranca. Es la solución que propone el profesor en el enunciado. Solo afecta a este servicio, y en Docker Desktop no estorba.
- **`node.store.allow_mmap: "false"` en Elasticsearch:** sin esto, Elasticsearch usa `mmap` para leer los índices y necesita `vm.max_map_count` de al menos 262144. En pcciberA-09 vale 65530, y cambiarlo pide `sudo` y se pierde al reiniciar. Sin `mmap`, Elasticsearch va algo más lento, pero para unos cuantos logs no se nota.
- **Elasticsearch sin seguridad** (`xpack.security.enabled: "false"`) y en un solo nodo (`discovery.type: single-node`), como en la documentación de Fluentd. Así no hay contraseñas ni certificados entre Fluentd, Elasticsearch y Kibana. Fluentd y Kibana llegan por la red interna; el 9200 se publica solo para comprobar los índices desde el navegador, como dice la NOTA del enunciado, y solo en `127.0.0.1`: sin contraseña, no conviene abrirlo a la red del aula. `ES_JAVA_OPTS: -Xms1g -Xmx1g` limita su memoria; sin límite, la calcula a partir de toda la RAM del PC.
- **`Productos.sql`:** el del ejemplo del profesor, con la columna `foto`, que es la que lee su `index.php`. El script del apartado de Kubernetes del enunciado es otro (con `tipo`, sin `foto`): con él, la app no mostraría nada. No hace falta `ALTER ROLE` ni `GRANT`: con `POSTGRES_USER: root` y `POSTGRES_PASSWORD: clave1`, root ya es superusuario con esa clave, y `POSTGRES_DB: ivan` crea la base.
- **La app va en las dos imágenes, Apache y PHP, y en la misma ruta (`/var/www/html`),** como en el ejemplo del profesor, que monta la misma carpeta en los dos: Apache solo pasa a PHP-FPM la ruta del archivo, y PHP lo lee de su propio disco. Además, Apache necesita su copia para encontrar `index.php` como página de inicio y para servir `index.html` y las fotos. Es mejor que el código vaya dentro de la imagen que en un volumen, como recomienda el enunciado para Kubernetes.
- **`pdo_pgsql` y `pgsql`:** `index.php` usa PDO, y con `pgsql` también funcionaría una app que use `pg_connect()`.
- **Las variables llegan a `$_ENV`:** la app las lee con `$_ENV["BBDD_…"]`. Funciona porque la imagen oficial de PHP no trae `php.ini` y PHP usa `variables_order = "EGPCS"` (la `E` es la de *environment*), y porque PHP-FPM tiene `clear_env = no` (`/usr/local/etc/php-fpm.d/docker.conf`). Sin eso, PHP-FPM borraría las variables de entorno antes de ejecutar el código. Comprobado dentro del contenedor `php`.
- **Healthchecks:** PostgreSQL está sano cuando acepta conexiones por la red; mientras ejecuta `Productos.sql`, solo escucha en un socket local. Elasticsearch, cuando responde a `_cluster/health`. Fluentd, cuando acepta conexiones en el 24224 dentro del contenedor. Con `condition: service_healthy`, cada servicio espera al anterior.
- **Logs con el driver `fluentd` de Docker:** el envío no lo hace un contenedor, sino el motor de Docker del PC. Por eso la dirección es `127.0.0.1:24224` y Fluentd tiene que publicar ese puerto. Se publica solo en `127.0.0.1`, porque solo lo usa el Docker de este PC. Con `fluentd-async: "true"`, Apache arranca aunque Fluentd no esté.
- **`fluentd-request-ack: "true"` y Apache esperando a que Fluentd esté sano:** lo único que no estaba previsto, y salió en las pruebas en clase.
  - **El fallo:** tras un `down` y un `up`, los mensajes de arranque de Apache y las primeras peticiones no llegaban a Elasticsearch. Las siguientes, sí.
  - **La causa:** `depends_on` solo esperaba a que el contenedor fluentd *arrancara*, y Fluentd tarda un segundo más en escuchar. Mientras tanto, `docker-proxy`, el programa de Docker que atiende los puertos publicados, ya aceptaba la conexión. Docker daba los logs por entregados, y el proxy los tiraba.
  - **El arreglo:** con el *healthcheck*, Apache arranca cuando Fluentd escucha de verdad. Con `request-ack`, Fluentd confirma cada envío y, si la confirmación no llega, Docker lo reenvía.
  - **Comprobado:** con fluentd parado, Apache sigue respondiendo y sus logs llegan todos (4 de 4) en cuanto Fluentd vuelve.
- **Un identificador para cada línea (`elasticsearch_genid`) y `request_timeout 30s`** (07/12/2026), lo mismo que la [parte 6](../6-kubernetes/README.md) desde el 28/11:
  - **El fallo:** en una prueba desde cero en casa, las 4 líneas del arranque de Apache salieron dos veces en Kibana.
  - **La causa:** el primer envío de Fluentd tardó más de 5 segundos (el límite por defecto), porque Elasticsearch estaba creando el índice del día con un disco lento. Elasticsearch sí había guardado las líneas, pero Fluentd dio el envío por fallido y lo repitió.
  - **El arreglo:** [`fluent.conf`](fluentd/fluent.conf) da a cada línea un identificador aleatorio al entrar en Fluentd, antes de guardarla para enviar, y Elasticsearch lo usa como `_id`. Un reenvío lleva los mismos identificadores y sobrescribe los documentos en lugar de duplicarlos. Además, espera hasta 30 segundos la respuesta.
- **La contraseña `clave1` está en el `docker-compose.yml`:** la fija el enunciado y solo sirve para este laboratorio. En la [parte 6](../6-kubernetes/README.md), la misma va en un *Secret* de Kubernetes.
- **Sin la línea `version:`** en el `docker-compose.yml`: Compose v2 la considera obsoleta y solo genera un aviso.

[Volver al índice](../README.md)
