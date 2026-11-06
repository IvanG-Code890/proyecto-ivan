# Parte 6 — Kubernetes: los cuatro primeros contenedores (2 puntos)

**Estado:** hecha y comprobada en clase (pcciberA-09).

Un único archivo, [`ivan-k8s.yaml`](ivan-k8s.yaml), despliega en Kubernetes los cuatro primeros contenedores de la [parte 5](../5-efk-php/README.md): PostgreSQL, Adminer, Apache y PHP. Cada uno tiene su Deployment y su Service. Los datos sensibles van en un Secret, y los de PostgreSQL, en un volumen persistente. El cluster es [kind](https://kind.sigs.k8s.io/), un Kubernetes de un nodo que corre dentro de un contenedor de Docker; lo describe [`kind-ivan.yaml`](kind-ivan.yaml).

```text
navegador ──> port-forward :9092 ──> Service apache (NodePort 30092) ──> pod apache ──(.php)──> Service php:9000 ──> pod php ──┐
navegador ──> port-forward :9091 ──> Service adminer (NodePort 30091) ──> pod adminer ──────────────────────────────────────────┤
                                                                                                                              v
                                                       Secret postgres-secreto ──> pod postgres <── Service postgres:5432
                                                       ConfigMap scriptinicial ──>      │
                                                                                PVC ── PV (/data/postgres-ivan en el nodo)
```

```text
6-kubernetes/
├── ivan-k8s.yaml      namespace, Secret, ConfigMap, PV y PVC, y Deployment y Service para cada contenedor
└── kind-ivan.yaml     el cluster kind "ivan", con la versión de Kubernetes fijada
```

Las imágenes de Apache y PHP salen de los Dockerfile de la parte 5 y están publicadas en Docker Hub: [`leviatan888/apache-ivan:1.0`](https://hub.docker.com/r/leviatan888/apache-ivan) y [`leviatan888/php-ivan:1.0`](https://hub.docker.com/r/leviatan888/php-ivan).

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
| Un archivo de Kubernetes que arranca los cuatro primeros contenedores de la parte 5 | [`ivan-k8s.yaml`](ivan-k8s.yaml): un Deployment y un Service para `postgres`, `adminer`, `php` y `apache`, en el namespace `ivan` |
| Generar antes las imágenes del servidor PHP y del servidor web | Construidas con [`php/Dockerfile`](../5-efk-php/php/Dockerfile) y [`apache/Dockerfile`](../5-efk-php/apache/Dockerfile) de la parte 5 y subidas a Docker Hub con la etiqueta fija `1.0`. Ver [Levantar](#3-levantar) |
| Volúmenes persistentes | El PersistentVolume `pv-postgres-ivan` y el PersistentVolumeClaim `pvc-postgres-ivan`, montado en `/var/lib/postgresql/data`. Los datos sobreviven al borrado del pod y a un `kubectl delete -f` |
| Secretos para los datos sensibles | El Secret `postgres-secreto` (usuario, contraseña y base). PostgreSQL lo carga con `envFrom` y PHP con `secretKeyRef`. La contraseña no aparece en ningún otro objeto |
| La base de datos se crea con un script | El ConfigMap `scriptinicial`, con `Productos.sql`, montado en `/docker-entrypoint-initdb.d/`, como en el ejemplo del enunciado |
| La app PHP en el navegador | http://localhost:9092, con `kubectl port-forward`. Ver [Comprobar](#4-comprobar) |
| Opcional: probar kind | El cluster es kind |

## 2. Requisitos

- **Docker**, el mismo de la parte 5. En pcciberA-09, Docker 29.5.2.
- **kubectl y kind.** Se instalan sin `sudo` en `~/.local/bin`, que en clase ya está en el `PATH`, comprobando el sha256 de cada uno:

  ```bash
  cd "$(mktemp -d)"
  curl -fsSLo kubectl https://dl.k8s.io/release/v1.37.2/bin/linux/amd64/kubectl
  curl -fsSLo kubectl.sha256 https://dl.k8s.io/release/v1.37.2/bin/linux/amd64/kubectl.sha256
  echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check          # "kubectl: La suma coincide"
  curl -fsSLo kind-linux-amd64 https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-linux-amd64
  curl -fsSLo kind-linux-amd64.sha256sum https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-linux-amd64.sha256sum
  sha256sum --check kind-linux-amd64.sha256sum                       # "kind-linux-amd64: La suma coincide"
  mkdir -p ~/.local/bin
  install -m 0755 kubectl ~/.local/bin/kubectl && install -m 0755 kind-linux-amd64 ~/.local/bin/kind
  kubectl version --client && kind version                           # v1.37.2 y kind v0.33.0
  ```

  Si la carpeta `~/.local/bin` no existía, Ubuntu solo la añade al `PATH` al abrir una sesión nueva: cierra la terminal y abre otra. En casa, lo mismo dentro de Ubuntu (WSL). kind funciona también con Docker Desktop.
- **Los puertos 9091 y 9092 libres** para el `port-forward`: la parte 5 tiene que estar parada (`docker compose down` en `5-efk-php`).
- **Acceso a Docker Hub.**
  - Las cuatro imágenes de los pods son públicas, y no hace falta sesión para descargarlas. Pero el nodo de kind las descarga sin sesión, y en clase cuentan para el límite de la IP del aula: son 4 descargas.
  - La imagen del nodo, `kindest/node`, la descarga Docker, así que usa tu `docker login` si lo has hecho.
  - Solo hace falta sesión, y con permiso de escritura, para volver a subir las imágenes.
- **Recursos:** unos 0,8 GB de RAM con los cuatro pods, y 1 GB de disco para la imagen del nodo.

## 3. Levantar

Los comandos se lanzan **dentro de la carpeta `6-kubernetes`**.

```bash
cd 6-kubernetes
kind create cluster --config kind-ivan.yaml        # unos 25 s; deja kubectl apuntando al contexto "kind-ivan"
kubectl get nodes                                  # ivan-control-plane, Ready (tarda unos segundos)
kubectl apply -f ivan-k8s.yaml                     # crea los 13 objetos
kubectl -n ivan rollout status deploy/postgres deploy/adminer deploy/php deploy/apache
```

- Es igual en casa y en clase. kind guarda la configuración de kubectl en `~/.kube/config`, fuera del repositorio.
- La primera vez, el nodo descarga las cuatro imágenes de Docker Hub. En clase, los pods estaban `Running` en unos 35 segundos.
- `Productos.sql` solo se ejecuta la primera vez, con el volumen vacío. Las siguientes, el log de postgres dice `Skipping initialization`.

**Volver a generar las imágenes** (solo si cambia la app o un Dockerfile). Se construyen desde la carpeta de la parte 5, con una etiqueta nueva:

```bash
cd ../5-efk-php
docker login                                       # con un token de lectura y escritura
docker build -t leviatan888/php-ivan:1.1 -f php/Dockerfile .
docker build -t leviatan888/apache-ivan:1.1 -f apache/Dockerfile .
docker push leviatan888/php-ivan:1.1
docker push leviatan888/apache-ivan:1.1
```

Después se cambia `1.0` por `1.1` en las dos líneas `image:` de `ivan-k8s.yaml` y se vuelve a lanzar `kubectl apply -f ivan-k8s.yaml`. Si la etiqueta no cambia, Kubernetes no se entera de que la imagen es otra.

## 4. Comprobar

**1. Todo lo que se ha creado:**

```bash
kubectl get all,pv,pvc,secret,configmap -n ivan
kubectl -n ivan logs deploy/postgres | grep -E 'initdb.d|GRANT|CREATE TABLE|INSERT'
```

Se ven los cuatro pods `1/1 Running`, los Services `adminer` y `apache` como `NodePort` y `php` y `postgres` como `ClusterIP`. El PV y el PVC salen `Bound`, el Secret con `DATA 3` y el ConfigMap `scriptinicial`. En el log de postgres, la primera vez: `running /docker-entrypoint-initdb.d/Productos.sql`, `GRANT`, `CREATE TABLE` e `INSERT 0 2`.

**2. La aplicación y Adminer.** `kubectl port-forward` lleva un puerto del PC a un Service del cluster y se queda en marcha hasta pulsar Ctrl+C. Se abre uno en cada terminal:

```bash
kubectl -n ivan port-forward svc/apache 9092:80        # terminal 1
kubectl -n ivan port-forward svc/adminer 9091:8080     # terminal 2
```

- http://localhost:9092: «Ivan Gastineau Laine» y la tabla Productos con sus dos filas, generada por PHP 8.4.27. Salida en clase (04/11/2026) de `curl -s http://localhost:9092/ | grep -o -E '<td>[^<]*</td>' | sed 's/<[^>]*>//g' | paste -sd'|'`:

  ```text
  1|MacBook Pro|Portátil ligero con sistema operativo macOS|Portatil|2|Samsung Pixel 10|Movil de alta gama|Smartphone
  ```

- http://localhost:9091: Adminer con Sistema PostgreSQL, servidor `postgres`, usuario `root`, contraseña `clave1` y base `ivan`. Entra, y en la lista de tablas aparece `productos`.
- En Linux, el nodo de kind también se alcanza por su IP, sin `port-forward`: `kubectl get nodes -o wide` la da (en clase, `172.18.0.2`), y http://172.18.0.2:30092 abre la app. En Docker Desktop esa IP no se ve desde Windows: allí, siempre con `port-forward`.

**3. PHP sin acceso público:** `kubectl -n ivan get svc php` da `ClusterIP`, sin NodePort. Solo se llega a él desde dentro del cluster, a través de Apache.

**4. El Secret:** la contraseña está en el Secret y en ningún otro objeto.

```bash
kubectl -n ivan get pods -o yaml | grep -c clave1                 # 0
kubectl -n ivan get configmap scriptinicial -o yaml | grep -c clave1   # 0
kubectl -n ivan get secret postgres-secreto -o jsonpath='{.data.POSTGRES_PASSWORD}'   # Y2xhdmUx
```

`Y2xhdmUx` es `clave1` en base64: un Secret está codificado, no cifrado. En la definición de los pods, PHP recibe `DB_PASSWORD` como una referencia, `secretKeyRef: postgres-secreto / POSTGRES_PASSWORD`, no como un valor.

**5. Persistencia:**

```bash
kubectl -n ivan delete pod -l app=postgres         # el Deployment crea otro pod
kubectl -n ivan rollout status deploy/postgres
kubectl -n ivan logs deploy/postgres | grep 'Skipping initialization'
```

La tabla sigue en http://localhost:9092. Probado en clase también con una fila añadida a mano, que siguió ahí después de borrar el pod, y después de un `kubectl delete -f ivan-k8s.yaml` y un nuevo `kubectl apply`.

**Capturas:** el profesor no las pide. Si hicieran falta: la terminal con `kubectl get all,pv,pvc,secret,configmap -n ivan`, y el navegador en http://localhost:9092 con la tabla.

## 5. Parar y limpiar

```bash
# Ctrl+C en las terminales de los port-forward
kubectl delete -f ivan-k8s.yaml        # borra los 13 objetos; los datos siguen en el nodo
kind delete cluster --name ivan        # borra el cluster entero, y con él los datos de PostgreSQL
```

- Después de `kubectl delete -f`, un nuevo `kubectl apply -f ivan-k8s.yaml` vuelve a encontrar los datos: el PV apunta a la misma carpeta del nodo, `/data/postgres-ivan`.
- **Después de reiniciar el PC:**
  - El nodo de kind es un contenedor de Docker (`ivan-control-plane`), con la política de reinicio `on-failure`, y kind no garantiza que vuelva solo. Si `docker ps` no lo muestra, se arranca con `docker start ivan-control-plane`.
  - Probado en clase con `docker stop` y `docker start` del nodo: la API volvió en 7 segundos, los cuatro pods se reiniciaron solos y los datos seguían.
  - Durante el primer medio minuto, la app puede dar **HTTP 500**, con `AH00898: DNS lookup failure for: php` en `kubectl -n ivan logs deploy/apache`. Es el DNS del cluster (CoreDNS), que todavía está arrancando: basta con esperar a que `kubectl -n kube-system get pods` lo muestre todo `1/1`.
  - Los `port-forward` se cortan al parar el nodo: hay que volver a lanzarlos.
  - Si el cluster no vuelve a estar `Ready`, se borra con `kind delete cluster --name ivan` y se crea de nuevo. Los datos se pierden.
- Para empezar con la base de datos vacía, sin borrar el cluster: `kubectl delete -f ivan-k8s.yaml && docker exec ivan-control-plane rm -rf /data/postgres-ivan` y otra vez `kubectl apply`.

## 6. Decisiones

- **kind, el cluster que sugiere el enunciado,** con la imagen del nodo fijada en [`kind-ivan.yaml`](kind-ivan.yaml): `kindest/node:v1.37.0` con su sha256, la de kind v0.33.0. Así cualquier PC crea el mismo cluster. kubectl v1.37.2 es de la misma versión de Kubernetes.
- **El userns-remap del Docker del aula no estorba:** kind lo detecta y arranca el contenedor del nodo con `--userns=host` (comprobado con `docker inspect`: `UsernsMode=host`).
- **Imágenes en Docker Hub, públicas y con la etiqueta fija `1.0`:**
  - Funcionan en cualquier cluster, sin construir nada después del `git clone`.
  - Con `latest`, Kubernetes las descargaría cada vez que crea un pod (`imagePullPolicy: Always`); con una etiqueta fija, solo la primera.
  - No llevan ninguna contraseña: la reciben del Secret al arrancar.
  - La otra forma, `kind load docker-image`, solo sirve para kind y obliga a construir las imágenes en cada PC antes de desplegar.
- **Los Services se llaman como los servicios del compose** (`postgres`, `php`). La configuración de Apache apunta a `php:9000` y la app a `postgres`, y dentro del namespace Kubernetes resuelve esos nombres por DNS. Por eso las imágenes de la parte 5 sirven sin cambios.
- **El Secret, dentro del YAML con `stringData`:** basta un `kubectl apply` para desplegarlo todo. La contraseña es la que fija el enunciado, y ya está en la parte 5. Si no se quisiera en el repositorio, se quitaría el Secret del archivo y se crearía antes, a mano, con `kubectl -n ivan create secret generic postgres-secreto --from-literal=POSTGRES_USER=root --from-literal=POSTGRES_PASSWORD=… --from-literal=POSTGRES_DB=ivan`.
- **El ConfigMap no lleva la línea `ALTER ROLE root WITH LOGIN PASSWORD 'clave1'`** del script del profesor. Un ConfigMap no es secreto, y con esa línea la contraseña quedaría fuera del Secret. No hace falta: con `POSTGRES_USER` y `POSTGRES_PASSWORD`, la imagen ya crea root con esa clave. El resto del script es el mismo de la parte 5, con la base `ivan`.
- **PV explícito con `hostPath` y `storageClassName: manual`:** se ve en el archivo qué volumen se usa y dónde están los datos. `manual` hace que el PVC se enlace a este PV y no a uno nuevo de la StorageClass por defecto de kind (`standard`). Con `persistentVolumeReclaimPolicy: Retain`, borrar el PVC no borra los datos.
- **`PGDATA` en una subcarpeta (`/var/lib/postgresql/data/pgdata`):** PostgreSQL no inicializa en una carpeta que no esté vacía, por ejemplo si un disco trae `lost+found`. La subcarpeta lo evita con cualquier tipo de volumen.
- **`strategy: Recreate` en postgres:** al actualizar, el pod viejo se para antes de arrancar el nuevo. Con la estrategia por defecto habría un momento con dos PostgreSQL sobre los mismos datos.
- **`readinessProbe` con `pg_isready` en postgres:** el Service solo le manda conexiones cuando acepta conexiones por la red. Mientras ejecuta `Productos.sql`, solo escucha en un socket local. Es lo mismo que el `healthcheck` de la parte 5.
- **Un Deployment por contenedor,** como recomienda el profesor: la base de datos y la aplicación nunca en el mismo pod.
- **NodePort para Adminer y Apache, ClusterIP para PHP y PostgreSQL:** se mantiene lo de la parte 5, donde solo se publicaban Adminer y Apache. Con kind se entra con `port-forward`, en los mismos puertos que en la parte 5 (9091 y 9092). En un cluster de varias máquinas, los NodePort 30091 y 30092 responden en la IP de cualquier nodo.
- **El código va dentro de las imágenes, no en un volumen,** como recomienda el enunciado.
- **Sin Fluentd, Elasticsearch ni Kibana:** el enunciado pide solo los cuatro primeros contenedores. Apache escribe sus logs en la salida estándar, y se ven con `kubectl -n ivan logs deploy/apache`.

[Volver al índice](../README.md)
