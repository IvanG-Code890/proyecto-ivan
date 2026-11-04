# Parte 5 — Docker: siete contenedores (2 puntos)

**Estado:** hecha y comprobada en clase (pcciberA-09).

Un [`docker-compose.yml`](docker-compose.yml) arranca siete contenedores, que forman dos circuitos:

- **La aplicación:** Apache recibe las peticiones en el puerto 9092 y pasa los archivos `.php` a PHP-FPM, que lee la tabla `Productos` de PostgreSQL. Adminer, en el 9091, administra la misma base de datos.
- **Los logs:** Docker envía todo lo que escribe Apache a Fluentd, Fluentd lo guarda en Elasticsearch y Kibana, en el 5601, lo enseña.

```text
navegador ──> :9092 apache ──(.php)──> php:9000 ──> postgres:5432 <── adminer <── :9091 navegador
                 │
                 └─ logs (driver fluentd de Docker) ──> 127.0.0.1:24224 fluentd ──> elasticsearch:9200 <── kibana <── :5601 navegador
```

Desde el PC solo se publican Adminer (9091), Apache (9092) y Kibana (5601), y Fluentd en `127.0.0.1:24224`, solo para el Docker del propio PC. PHP, PostgreSQL y Elasticsearch quedan dentro de la red interna de Docker.

```text
5-efk-php/
├── docker-compose.yml     los siete servicios
├── Productos.sql          crea la tabla Productos (script del profesor)
├── app/index.php          la aplicación: muestra la tabla Productos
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
| … y un volumen para crear la base de datos | `./Productos.sql:/docker-entrypoint-initdb.d/Productos.sql`. [`Productos.sql`](Productos.sql) es el script del profesor, con la base `ivan` |
| **2. Adminer**, conectado a PostgreSQL, en el puerto 9091 | Servicio `adminer`: `9091:8080` y `ADMINER_DEFAULT_SERVER: postgres` |
| **3. Apache** en el puerto 9092, que pasa al contenedor PHP todos los archivos PHP | Servicio `apache`: `9092:80`. [`apache/php-fpm.conf`](apache/php-fpm.conf) manda cada `.php` a `proxy:fcgi://php:9000` |
| … y envía todos sus logs a Fluentd | `logging: driver: fluentd` en el servicio `apache`: los dos canales, el de accesos (`stdout`) y el de errores (`stderr`) |
| **4. PHP** con las variables de entorno para PostgreSQL y sin acceso público | Servicio `php`: `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` y `DB_PASSWORD`. No tiene `ports:` |
| … con la aplicación de ejemplo montada | [`app/index.php`](app/index.php), copiada dentro de la imagen por [`php/Dockerfile`](php/Dockerfile). Ver [Decisiones](#6-decisiones) |
| **5. Fluentd**: recibe los logs de Apache y los envía a Elasticsearch | Servicio `fluentd`: [`fluentd/fluent.conf`](fluentd/fluent.conf) escucha en el 24224 y guarda en `elasticsearch:9200`, en los índices `apache-AAAAMMDD`. Se usa la opción `logging`, que admite el enunciado |
| **6. Elasticsearch** | Servicio `elasticsearch`: un solo nodo, con los datos en el volumen `esdatos` |
| **7. Kibana** en el puerto 5601, conectado a Elasticsearch | Servicio `kibana`: `5601:5601` y `ELASTICSEARCH_HOSTS: http://elasticsearch:9200` |
| La app PHP con la tabla de productos y Kibana con los logs de Apache, en el navegador | http://localhost:9092 y http://localhost:5601, con el *data view* `apache-*`. Ver [Comprobar](#4-comprobar) |

## 2. Requisitos

- Docker con Compose v2, la orden `docker compose` (con espacio). Probado en clase con Docker 29.5.2 y Compose 5.1.4. En casa, Docker Desktop con la integración en WSL activada, y los comandos lanzados desde Ubuntu (WSL), donde existe `$HOME`.
- BuildKit, el constructor por defecto desde Docker 23 y el de Docker Desktop: lo necesita `COPY --chmod`.
- Libres los puertos 9091, 9092 y 5601, y el 24224 en `127.0.0.1`: `ss -ltn | grep -E ':(9091|9092|5601|24224) '` no tiene que sacar nada.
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
mkdir -p ~/datos-postgressql     # con dos "s", como en el enunciado
docker compose up -d --build     # construye apache, php y fluentd, y arranca los siete
docker compose ps                # siete "Up"; postgres, elasticsearch y fluentd, además, "(healthy)"
```

- Compose arranca los servicios en orden: postgres antes que php; Elasticsearch antes que Fluentd y Kibana; Fluentd antes que Apache. Espera a que cada uno esté sano (`healthy`) antes de arrancar el siguiente. En clase, con las imágenes ya descargadas, `up -d` tarda menos de un minuto.
- Kibana tarda un minuto más en abrir su web. Hasta entonces, http://localhost:5601 responde «Kibana server is not ready yet».
- Es igual en casa (WSL con Docker Desktop) y en clase. En pcciberA-09 Docker funciona sin `sudo`, porque el usuario está en el grupo `docker`. En un PC donde haga falta `sudo docker compose up -d --build`, ojo: con `sudo`, `$HOME` puede ser `/root`, y la carpeta de datos acabaría en `/root/datos-postgressql`.
- Si el PC solo tiene `docker-compose`, con guion, sirve si es la v2 (`docker-compose version` dice 2.x): `docker-compose up -d --build`.
- `Productos.sql` solo se ejecuta la primera vez, con `~/datos-postgressql` vacía. Las siguientes, el log de postgres dice `Skipping initialization` y la tabla sigue como estaba.

## 4. Comprobar

**1. La aplicación:** http://localhost:9092. Sale «Ivan Gastineau Laine» y la tabla Productos, con sus dos filas.

```bash
curl -s http://localhost:9092/ | grep -o -E '<td>[^<]*</td>' | sed 's/<[^>]*>//g' | paste -sd'|'
```

Salida en clase (04/11/2026):

```text
1|MacBook Pro|Portátil ligero con sistema operativo macOS|Portatil|2|Samsung Pixel 10|Movil de alta gama|Smartphone
```

Al pie, la página dice «Página generada por PHP 8.4.27 en el contenedor php»: ha pasado por Apache → PHP → PostgreSQL.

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

**4. Los logs llegan a Elasticsearch:** recarga la página del 9092 unas cuantas veces y pregunta a Elasticsearch, desde dentro de su contenedor, porque no publica ningún puerto:

```bash
docker compose exec elasticsearch curl -s "localhost:9200/_cat/indices/apache-*?v&h=index,docs.count"
docker compose exec elasticsearch curl -s "localhost:9200/apache-*/_search?size=2&sort=@timestamp:desc&_source=@timestamp,source,log"
```

Sale un índice por día (`apache-20261104`) con un documento por línea de log: los accesos (`"source":"stdout"`, como `"GET / HTTP/1.1" 200 794`) y los mensajes de Apache (`"source":"stderr"`, como `AH00489: Apache/2.4.69 (Unix) configured -- resuming normal operations`). Mientras se depura, `docker compose logs fluentd` enseña cada línea que llega.

**5. Kibana:** http://localhost:5601.

1. Menú (☰) → **Discover** → **Create data view**.
2. Nombre: `Logs de Apache`. *Index pattern*: `apache-*`. *Timestamp field*: `@timestamp`.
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

- **`index.php` propio:** el enunciado se refiere al ejemplo de la carpeta de tareas de Docker del aula virtual, que no estaba disponible al hacer la parte. [`app/index.php`](app/index.php) hace lo mismo: se conecta a PostgreSQL con las variables de entorno y muestra la tabla Productos. Para usar el ejemplo del profesor basta con copiarlo en `app/` y, si su código lee otras variables (`getenv('…')`), poner esos nombres en el bloque `environment` del servicio `php`.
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
- **Elasticsearch sin seguridad** (`xpack.security.enabled: "false"`) y en un solo nodo (`discovery.type: single-node`), como en la documentación de Fluentd. Así no hay contraseñas ni certificados entre Fluentd, Elasticsearch y Kibana. No publica ningún puerto: Fluentd y Kibana llegan por la red interna. `ES_JAVA_OPTS: -Xms1g -Xmx1g` limita su memoria; sin límite, la calcula a partir de toda la RAM del PC.
- **`Productos.sql`:** es el script del enunciado, cambiando solo la base `sergio` por `ivan`. Con `POSTGRES_USER: root`, root ya es superusuario y tiene esa clave, así que `ALTER ROLE` y `GRANT` no cambian nada, pero tampoco fallan. Con la base `sergio`, el `GRANT` fallaría y la inicialización se pararía.
- **La app va en las dos imágenes, Apache y PHP, y en la misma ruta (`/var/www/html`):** Apache solo pasa a PHP-FPM la ruta del archivo, y PHP lo lee de su propio disco. Además, Apache necesita su copia para encontrar `index.php` como página de inicio. Es mejor que el código vaya dentro de la imagen que en un volumen, como recomienda el enunciado para Kubernetes.
- **`pdo_pgsql` y `pgsql`:** `index.php` usa PDO, y con `pgsql` también funcionaría una app que use `pg_connect()`. `clear_env = no`, para que `getenv()` vea las variables, ya viene en la imagen oficial (`/usr/local/etc/php-fpm.d/docker.conf`).
- **Healthchecks:** PostgreSQL está sano cuando acepta conexiones por la red; mientras ejecuta `Productos.sql`, solo escucha en un socket local. Elasticsearch, cuando responde a `_cluster/health`. Fluentd, cuando acepta conexiones en el 24224 dentro del contenedor. Con `condition: service_healthy`, cada servicio espera al anterior.
- **Logs con el driver `fluentd` de Docker:** el envío no lo hace un contenedor, sino el motor de Docker del PC. Por eso la dirección es `127.0.0.1:24224` y Fluentd tiene que publicar ese puerto. Se publica solo en `127.0.0.1`, porque solo lo usa el Docker de este PC. Con `fluentd-async: "true"`, Apache arranca aunque Fluentd no esté.
- **`fluentd-request-ack: "true"` y Apache esperando a que Fluentd esté sano:** lo único que no estaba previsto, y salió en las pruebas en clase.
  - **El fallo:** tras un `down` y un `up`, los mensajes de arranque de Apache y las primeras peticiones no llegaban a Elasticsearch. Las siguientes, sí.
  - **La causa:** `depends_on` solo esperaba a que el contenedor fluentd *arrancara*, y Fluentd tarda un segundo más en escuchar. Mientras tanto, `docker-proxy`, el programa de Docker que atiende los puertos publicados, ya aceptaba la conexión. Docker daba los logs por entregados, y el proxy los tiraba.
  - **El arreglo:** con el *healthcheck*, Apache arranca cuando Fluentd escucha de verdad. Con `request-ack`, Fluentd confirma cada envío y, si la confirmación no llega, Docker lo reenvía.
  - **Comprobado:** con fluentd parado, Apache sigue respondiendo y sus logs llegan todos (4 de 4) en cuanto Fluentd vuelve.
- **La contraseña `clave1` está en el `docker-compose.yml`:** la fija el enunciado y solo sirve para este laboratorio. En la [parte 6](../6-kubernetes/README.md), la misma va en un *Secret* de Kubernetes.
- **Sin la línea `version:`** en el `docker-compose.yml`: Compose v2 la considera obsoleta y solo genera un aviso.

[Volver al índice](../README.md)
