# Parte 6 — Kubernetes: los siete contenedores de la parte 5 (2 puntos)

**Estado:** hecha y comprobada desde cero en clase (pcciberA-09, 02/12/2026) y en casa (Ubuntu en WSL con Docker Desktop, 28/11/2026), con un cluster nuevo que descargó las imágenes de Docker Hub. Desde el 04/12/2026 se levanta con un comando, `./levantar.sh`, y se entra sin `port-forward`: comprobado en casa ese día desde cero (`kind delete cluster` y `./levantar.sh`: 10 minutos con el disco lento de casa; la app, Adminer y Kibana respondieron en `localhost` desde Ubuntu y desde Windows). El 05/12/2026, en casa, probado también borrando solo lo desplegado (`kubectl delete -f ivan-k8s.yaml` y `./levantar.sh`, con el nodo en marcha y con el nodo parado: los datos y el *data view* siguen), y otra vez desde cero. El 09/12/2026, probada también fuera de kind, en un cluster kubeadm de tres máquinas con workers de 2 GB (ver [En otro cluster](#en-otro-cluster-por-ejemplo-el-de-clase-con-vagrant-ssh-controlplane)). Desde ese día, Elasticsearch tiene 512 MB de heap, y él y Kibana declaran su memoria (`resources`): comprobado en ese cluster y en kind, borrando solo lo desplegado y con `./levantar.sh` (4 minutos y 51 segundos en casa; los datos y el *data view* siguen).

Un único archivo, [`ivan-k8s.yaml`](ivan-k8s.yaml), despliega en Kubernetes los siete contenedores de la [parte 5](../5-efk-php/README.md): PostgreSQL, Adminer, Apache y PHP, con la app y las páginas estáticas del ejemplo del profesor, y Fluentd, Elasticsearch y Kibana para los logs de Apache. Cada uno tiene su Deployment (Fluentd, un DaemonSet) y su Service. Los datos sensibles van en un Secret, y los de PostgreSQL y Elasticsearch, en volúmenes persistentes. El cluster es [kind](https://kind.sigs.k8s.io/), un Kubernetes de un nodo que corre dentro de un contenedor de Docker; lo describe [`kind-ivan.yaml`](kind-ivan.yaml).

```text
navegador ──> localhost:9092 ──> Service apache (NodePort 30092) ──> pod apache ──(.php)──> Service php:9000 ──> pod php ──┐
navegador ──> localhost:9091 ──> Service adminer (NodePort 30091) ──> pod adminer ──────────────────────────────────────────┤
                                                                                                                              v
                                                       Secret postgres-secreto ──> pod postgres <── Service postgres:5432
                                                       ConfigMap scriptinicial ──>      │
                                                                                PVC ── PV (/data/postgres-ivan en el nodo)

pod apache ──(su salida)──> /var/log/containers/apache-*.log en el nodo ──> pod fluentd (DaemonSet) ──┐
                                                                                                      v
navegador ──> localhost:5601 ──> Service kibana (NodePort 30601) ──> pod kibana ──> Service elasticsearch:9200 ──> pod elasticsearch
                                                                                                                         │
                                                                                      PVC ── PV (/data/elasticsearch-ivan en el nodo)
```

Los puertos 9091, 9092 y 5601 del PC los abre kind al crear el cluster, y llevan a los NodePort de cada Service: no hace falta `kubectl port-forward`.

```text
6-kubernetes/
├── levantar.sh        lo levanta todo con un comando: crea el cluster (si no existe), aplica ivan-k8s.yaml y espera a los siete
├── ivan-k8s.yaml      namespace, Secret, ConfigMaps, PV y PVC, y Deployment (o DaemonSet) y Service para cada contenedor
└── kind-ivan.yaml     el cluster kind "ivan", con la versión de Kubernetes fijada y los puertos 9091, 9092 y 5601 abiertos en el PC
```

Las imágenes de PHP, Apache y Fluentd salen de los Dockerfile de la parte 5 y están publicadas en Docker Hub: [`leviatan888/php-ivan:1.1`](https://hub.docker.com/r/leviatan888/php-ivan), [`leviatan888/apache-ivan:1.1`](https://hub.docker.com/r/leviatan888/apache-ivan) y [`leviatan888/fluentd-ivan:1.0`](https://hub.docker.com/r/leviatan888/fluentd-ivan).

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
| Un archivo de Kubernetes que arranca los contenedores de la parte 5 | [`ivan-k8s.yaml`](ivan-k8s.yaml), en el namespace `ivan`: un Deployment y un Service para `postgres`, `adminer`, `php`, `apache`, `elasticsearch` y `kibana`, y un DaemonSet para `fluentd` |
| Generar antes las imágenes del servidor PHP, de Apache y de Fluentd | Construidas con [`php/Dockerfile`](../5-efk-php/php/Dockerfile), [`apache/Dockerfile`](../5-efk-php/apache/Dockerfile) y [`fluentd/Dockerfile`](../5-efk-php/fluentd/Dockerfile) de la parte 5 y subidas a Docker Hub con etiquetas fijas. Ver [Levantar](#3-levantar) |
| Volúmenes persistentes | Dos PersistentVolume con su PersistentVolumeClaim: `pv-postgres-ivan` (los datos de PostgreSQL) y `pv-elasticsearch-ivan` (los logs y el *data view* de Kibana). Sobreviven al borrado de los pods y a un `kubectl delete -f` |
| Secretos para los datos sensibles | El Secret `postgres-secreto` (usuario, contraseña y base). PostgreSQL lo carga con `envFrom` y PHP con `secretKeyRef`. La contraseña no aparece en ningún otro objeto |
| La base de datos se crea con un script | El ConfigMap `scriptinicial`, con el `Productos.sql` de la parte 5, montado en `/docker-entrypoint-initdb.d/`, como en el ejemplo del enunciado |
| La app PHP en el navegador | http://localhost:9092: kind abre el puerto en el PC. Ver [Comprobar](#4-comprobar) |
| Los logs de Apache en Elasticsearch y Kibana | Fluentd los lee del nodo y los guarda en índices `apache-AAAAMMDD`; Kibana, en http://localhost:5601, con el *data view* `apache-*` |
| Opcional: probar kind | El cluster es kind |

## 2. Requisitos

- **Docker.** En casa, Docker Desktop 28.5.1 con la integración de WSL; en pcciberA-09, Docker 29.5.2.
- **kubectl y kind.** Se instalan sin `sudo` en `~/.local/bin`, comprobando el sha256 de cada uno:

  ```bash
  cd "$(mktemp -d)"
  curl -fsSLo kubectl https://dl.k8s.io/release/v1.37.2/bin/linux/amd64/kubectl
  curl -fsSLo kubectl.sha256 https://dl.k8s.io/release/v1.37.2/bin/linux/amd64/kubectl.sha256
  echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check          # "kubectl: La suma coincide" (o "OK")
  curl -fsSLo kind-linux-amd64 https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-linux-amd64
  curl -fsSLo kind-linux-amd64.sha256sum https://github.com/kubernetes-sigs/kind/releases/download/v0.33.0/kind-linux-amd64.sha256sum
  sha256sum --check kind-linux-amd64.sha256sum                       # "kind-linux-amd64: La suma coincide" (o "OK")
  mkdir -p ~/.local/bin
  install -m 0755 kubectl ~/.local/bin/kubectl && install -m 0755 kind-linux-amd64 ~/.local/bin/kind
  kubectl version --client && kind version                           # v1.37.2 y kind v0.33.0
  ```

  - Si la carpeta `~/.local/bin` no existía, Ubuntu solo la añade al `PATH` al abrir una sesión nueva: cierra la terminal y abre otra.
  - En casa, Docker Desktop trae su propio kubectl (v1.34) en `/usr/local/bin`. `~/.local/bin` va antes en el `PATH`, así que se usa el v1.37.2: compruébalo con `command -v kubectl`.
- **Los puertos 9091, 9092 y 5601 libres:** kind los abre al crear el cluster, y si alguno está ocupado, `kind create cluster` falla. Los usa también la parte 5, que tiene que estar parada (`docker compose down` en `5-efk-php`).
- **Acceso a los registros de imágenes.**
  - Las siete imágenes de los pods son públicas, y no hace falta sesión para descargarlas. Cinco son de Docker Hub (`postgres`, `adminer` y las tres `leviatan888/…`), y en clase cuentan para el límite de descargas de la IP del aula. Elasticsearch y Kibana vienen de `docker.elastic.co`.
  - La imagen del nodo, `kindest/node`, la descarga Docker, así que usa tu `docker login` si lo has hecho.
  - Solo hace falta sesión, y con permiso de escritura, para volver a subir las imágenes.
- **Recursos:**
  - **RAM:** unos 2 GB los siete pods y 2,75 GB el nodo de kind entero (medido en casa el 09/12/2026, con Elasticsearch a 512 MB; antes, con 1 GB, unos 4,5 GB). En un cluster de varios nodos, dos workers de 2 GB: ver [En otro cluster](#en-otro-cluster-por-ejemplo-el-de-clase-con-vagrant-ssh-controlplane).
  - **Disco:** unos 3 GB: 1,3 GB la imagen del nodo y 1,7 GB las de los pods, de las que Elasticsearch y Kibana son 1,2 GB.

## 3. Levantar

Un solo comando, **dentro de la carpeta `6-kubernetes`**:

```bash
cd 6-kubernetes
./levantar.sh            # o: bash levantar.sh
```

[`levantar.sh`](levantar.sh) lanza tres órdenes, una detrás de otra, y se para si alguna falla. Se pueden lanzar también a mano:

```bash
kind create cluster --config kind-ivan.yaml        # el cluster, con los puertos 9091, 9092 y 5601; deja kubectl en el contexto "kind-ivan"
kubectl apply -f ivan-k8s.yaml                     # crea los 21 objetos
kubectl -n ivan wait --for=condition=Available --timeout=20m deployment/postgres deployment/adminer deployment/php deployment/apache deployment/elasticsearch deployment/kibana   # los seis Deployments listos
kubectl -n ivan rollout status ds/fluentd --timeout=20m                           # y el DaemonSet de Fluentd
```

Termina con `Listo:` y las direcciones: la app en http://localhost:9092, Adminer en http://localhost:9091 y Kibana en http://localhost:5601.

- Es igual en casa y en clase. kind guarda la configuración de kubectl en `~/.kube/config`, fuera del repositorio.
- **Si no hay kind**, por ejemplo dentro del master de otro cluster, el script no crea ningún cluster: despliega en el que ya usa kubectl. Ver [En otro cluster](#en-otro-cluster-por-ejemplo-el-de-clase-con-vagrant-ssh-controlplane).
- **Si el cluster `ivan` ya existe** (por ejemplo, después de borrar solo lo desplegado, ver [Parar y limpiar](#5-parar-y-limpiar)), el script no lo crea otra vez: dice `El cluster "ivan" ya existe`, arranca el nodo si estaba parado, espera a que conteste su API y sigue con `kubectl apply` y la espera.
- Antes, comprueba que ese cluster tiene los puertos 9091, 9092 y 5601. Uno creado antes del 04/12/2026 no los tiene, y kind solo los abre al crear el cluster: en ese caso el script se para y dice cómo borrarlo para crearlo de nuevo.
- La primera vez, el nodo descarga las siete imágenes. En clase (pcciberA-09, 02/12/2026), todo estaba listo a los 2 minutos y cuarto del `kind delete` + `kind create`, con la imagen del nodo ya descargada. En casa, entre 5 y 12 minutos después del `kind create` (con el disco lento de casa, ver [Decisiones](#6-decisiones)). Lo último es Kibana, que en su primer arranque crea unos 30 índices internos en Elasticsearch.
- Mientras Elasticsearch arranca, el pod de Fluentd sale como `Init:0/1`: espera a que conteste. Ver [Decisiones](#6-decisiones).
- `Productos.sql` solo se ejecuta la primera vez, con el volumen vacío. Las siguientes, el log de postgres dice `Skipping initialization`.
- **En casa, postgres puede salir con `RESTARTS 1` la primera vez** (05/12/2026). Crea la base y ejecuta `Productos.sql` bien, pero después apaga su servidor temporal para arrancar el definitivo, y ese apagado tiene 60 segundos de plazo; con el disco lento de casa tardó más (`pg_ctl: server does not shut down`) y el contenedor salió con error. Kubernetes lo arrancó otra vez, encontró la base hecha y siguió con los datos bien. Las líneas de `Productos.sql` quedan entonces en el log del arranque anterior: `kubectl -n ivan logs deploy/postgres --previous`. En clase, con el disco rápido, no ha pasado.

### En otro cluster (por ejemplo, el de clase, con `vagrant ssh controlplane`)

`ivan-k8s.yaml` sirve en cualquier cluster de Kubernetes: no tiene nada de kind. Lo de kind es `kind-ivan.yaml`, que en otro cluster no se usa. `levantar.sh` sirve en los dos: si no encuentra `kind`, no crea ningún cluster y despliega en el que ya usa kubectl.

**Probado el 09/12/2026** en un cluster kubeadm de tres máquinas, el de la [parte 7](../7-cluster/README.md): un master y dos workers de 2 GB, con Kubernetes 1.37.2 y containerd. Se entró en el master como se entraría con `vagrant ssh controlplane`. Los siete estuvieron listos en 5 minutos y 16 segundos, y la app, Adminer, Kibana y los logs de Apache en Elasticsearch funcionaron, por la IP de los dos workers. También con `bash levantar.sh`, sin kind y lanzado desde otra carpeta: código 0 en 4 minutos y 17 segundos, y las direcciones que escribe al final, con HTTP 200. Si kubectl no llega al cluster, el script se para sin desplegar nada.

1. Entrar en el master del cluster, en la máquina donde está y en la carpeta de su Vagrantfile:

   ```bash
   vagrant ssh controlplane
   ```

2. Tener la carpeta `6-kubernetes` dentro de la VM, o al menos `ivan-k8s.yaml` y `levantar.sh`. Vagrant comparte con la VM la carpeta del Vagrantfile, en `/vagrant`, salvo que su Vagrantfile lo desactive: se copia ahí desde fuera, y dentro es `/vagrant/6-kubernetes`. También vale clonar el repositorio dentro de la VM.
3. Desplegar y esperar, con el script:

   ```bash
   cd /vagrant/6-kubernetes
   bash levantar.sh       # "No hay kind", los nodos del cluster, los 21 objetos, la espera y "Listo:" con la IP de un nodo
   ```

   - Con `bash levantar.sh` funciona aunque la carpeta compartida no conserve el permiso de ejecución.
   - Si kubectl no llega al cluster, el script se para y dice cómo probar con la configuración de root: `sudo KUBECONFIG=/etc/kubernetes/admin.conf bash levantar.sh`.

   O a mano, con las mismas órdenes que el script, sin la parte de kind:

   ```bash
   kubectl apply -f /vagrant/ivan-k8s.yaml           # los 21 objetos
   kubectl -n ivan wait --for=condition=Available deployment/postgres deployment/adminer deployment/php deployment/apache deployment/elasticsearch deployment/kibana --timeout=20m
   kubectl -n ivan rollout status ds/fluentd --timeout=20m
   kubectl -n ivan get pods -o wide                   # los siete 1/1, y en qué nodo está cada uno
   kubectl get nodes -o wide                          # la IP de cada nodo (INTERNAL-IP)
   ```

   La espera nombra los seis Deployments en lugar de usar `--all`. Con `--all` esperaría también a cualquier otro Deployment del namespace `ivan` que no sea de esta parte: en la prueba esperó a la app de la parte 7, que estaba en ese namespace.
4. Abrir el navegador con la IP de cualquier nodo: `http://<IP>:30092` (la app), `http://<IP>:30091` (Adminer) y `http://<IP>:30601` (Kibana). Aquí no hay `localhost:9092`, que es un puerto que abre kind en el PC. Si los nodos están en una red privada de VirtualBox (192.168.56.x), solo se llega desde la máquina del cluster.
5. Borrar: `kubectl delete -f /vagrant/ivan-k8s.yaml`.

**En un cluster de varios nodos hay que tener en cuenta:**
- **La memoria.** Elasticsearch y Kibana piden 1 GiB cada uno (`resources.requests`), así que en workers de 2 GB van a nodos distintos. Pueden usar como máximo 1,5 GiB Elasticsearch y 1,25 GiB Kibana (`limits`).
  - Hacen falta dos workers de 2 GB. En la prueba, Elasticsearch usaba 1021 MB y Kibana 729 MB.
  - Si ningún nodo tiene esa memoria libre, el pod se queda en `Pending`, y `kubectl -n ivan describe pod` dice `Insufficient memory`.
  - Antes de este cambio, un worker de 2 GB se quedó colgado: ver [Decisiones](#6-decisiones).
- **Los datos se quedan en un nodo.** Cada PV es una carpeta (`hostPath`) del nodo donde arranca el pod.
  - Si al volver a desplegar, PostgreSQL o Elasticsearch caen en otro nodo, empiezan con la carpeta vacía de ese nodo. La tabla sale igual, porque `Productos.sql` se vuelve a ejecutar, pero no los cambios ni el *data view* de antes. Pasó en la prueba.
  - Para evitarlo haría falta un almacenamiento compartido entre los nodos, por ejemplo NFS, o atar esos dos pods a un nodo. En kind no pasa: tiene un solo nodo.
- **Los NodePort son de todo el cluster.** Si otro despliegue del mismo cluster ya usa el 30091, el 30092 o el 30601, el `apply` falla en ese Service con `provided port is already allocated`. Se cambia su `nodePort:` en el archivo, a otro entre 30000 y 32767.
- **Lo demás no choca con otros despliegues.** El namespace, los PV y las carpetas del nodo llevan `ivan`, y Fluentd, con un pod en cada worker, solo lee los logs de este Apache. Los lee en el formato de containerd (CRI), el de cualquier cluster kubeadm actual.

**Volver a generar las imágenes** (solo si cambia la app o un Dockerfile). Se construyen desde la carpeta de la parte 5, con una etiqueta nueva:

```bash
cd ../5-efk-php
docker build -t leviatan888/php-ivan:1.1 -f php/Dockerfile .
docker build -t leviatan888/apache-ivan:1.1 -f apache/Dockerfile .
docker build -t leviatan888/fluentd-ivan:1.0 fluentd
docker login                                       # con un token de lectura y escritura
docker push leviatan888/php-ivan:1.1
docker push leviatan888/apache-ivan:1.1
docker push leviatan888/fluentd-ivan:1.0
```

- Después se cambia la etiqueta en las líneas `image:` de `ivan-k8s.yaml` y se vuelve a lanzar `kubectl apply -f ivan-k8s.yaml`. Si la etiqueta no cambia, Kubernetes no se entera de que la imagen es otra.
- Para probar una imagen antes de subirla: `kind load docker-image leviatan888/php-ivan:1.1 --name ivan` la mete en el nodo sin pasar por Docker Hub.

## 4. Comprobar

**1. Todo lo que se ha creado:**

```bash
kubectl get all,pv,pvc,secret,configmap -n ivan
kubectl -n ivan logs deploy/postgres | grep -E 'initdb.d|CREATE TABLE|INSERT'
```

- Los siete pods salen `1/1 Running`.
- Los Services `adminer`, `apache` y `kibana` son `NodePort`, y `php`, `postgres` y `elasticsearch`, `ClusterIP`.
- Los dos PV y los dos PVC salen `Bound`, cada PVC con su PV.
- El Secret sale con `DATA 3`, y están los ConfigMap `scriptinicial` y `fluentd-config`.
- En el log de postgres, la primera vez: `running /docker-entrypoint-initdb.d/Productos.sql`, `CREATE TABLE` e `INSERT 0 2`.

**2. La aplicación y Adminer**, directamente en el navegador:

- http://localhost:9092: «PRODUCTOS DISPONIBLES», «Ivan Gastineau Laine» y la tabla Productos, cada fila con su foto:

  ```bash
  curl -s http://localhost:9092/ | grep -oE "<img src='[^']*'></td><td>[^<]*</td><td>[^<]*" | sed -E "s#<img src='([^']*)'></td><td>([^<]*)</td><td>#\1 | \2 | #"
  ```

  Salida en casa (28/11/2026) y en clase (02/12/2026):

  ```text
  foto1.png | Ordenador ASUS | Portátil ligero y muy recomendable
  foto2.png | Ordenador MSI | Portatil alta gama
  ```

- Las páginas estáticas, servidas por Apache: http://localhost:9092/index.html («HOLA» y el nombre del autor), http://localhost:9092/foto1.png y http://localhost:9092/foto2.png.
- http://localhost:9091: Adminer con Sistema PostgreSQL, servidor `postgres`, usuario `root`, contraseña `clave1` y base `ivan`. Entra, y en la lista de tablas aparece `productos`.
**3. Los logs llegan a Elasticsearch.** Recarga la página del 9092 unas cuantas veces y pregunta a Elasticsearch por su puerto 9200, desde dentro de su pod (en la parte 5, en cambio, el 9200 se abre en el PC):

```bash
kubectl -n ivan exec deploy/elasticsearch -c elasticsearch -- curl -s "localhost:9200/_cat/indices/apache-*?v&h=health,index,docs.count"
kubectl -n ivan exec deploy/elasticsearch -c elasticsearch -- curl -s "localhost:9200/apache-*/_search?size=2&sort=@timestamp:desc&_source=@timestamp,stream,log"
```

- Sale un índice por día (`apache-20261128`, en `yellow`: con un solo nodo, la réplica no tiene dónde ir) con un documento por línea de log.
- Cada documento tiene la línea (`log`), si salió por la salida estándar o por la de errores (`stream`: los accesos, como `"GET / HTTP/1.1" 200 814`, en `stdout`; los mensajes de Apache, como `AH00489: Apache/2.4.69 (Unix) configured`, en `stderr`), la hora (`@timestamp`) y el archivo del nodo del que salió (`@log_name`).
- Mientras se depura, `kubectl -n ivan logs ds/fluentd` enseña cada línea que llega.
- **En el navegador, como en la parte 5:** Elasticsearch es ClusterIP y kind no abre el 9200 en el PC, pero se puede abrir un momento con `kubectl -n ivan port-forward svc/elasticsearch 9200:9200` (se queda en marcha: en otra terminal, o `Ctrl+C` al acabar). Mientras tanto, http://localhost:9200/_cat/indices?v. Con la parte 5 parada, el 9200 está libre. Justo después de arrancar un nodo parado (`docker start ivan-control-plane`), puede fallar con `pod does not exist`: la API aún enseña los pods de antes de pararlo. Hay que esperar a que `kubectl -n ivan get pods` muestre `RESTARTS 1` (en casa, el 07/12/2026, unos 4 minutos).

**4. Kibana,** en http://localhost:5601: menú (☰) → **Discover** → **Create data view**. Nombre: `Logs de Apache`. *Index pattern*: `apache-*`. *Timestamp field*: `@timestamp`. **Save data view to Kibana**. Salen las líneas de log de Apache. Si no sale nada, amplía el rango de tiempo, arriba a la derecha (por ejemplo, *Last 24 hours*). Lo mismo, sin el navegador, con la API de Kibana:

```bash
curl -s -X POST http://localhost:5601/api/data_views/data_view -H 'kbn-xsrf: true' -H 'Content-Type: application/json' \
  -d '{"data_view":{"title":"apache-*","name":"Logs de Apache","timeFieldName":"@timestamp"}}'
```

El *data view* se guarda en Elasticsearch, en su volumen persistente. Hasta que Kibana está listo, http://localhost:5601 responde «Kibana server is not ready yet».

**5. PHP sin acceso público:** `kubectl -n ivan get svc php` da `ClusterIP`, sin NodePort. Solo se llega a él desde dentro del cluster, a través de Apache.

**6. El Secret:** la contraseña está en el Secret y en ningún otro objeto.

```bash
kubectl -n ivan get pods -o yaml | grep -c clave1                 # 0
kubectl -n ivan get configmap -o yaml | grep -c clave1            # 0
kubectl -n ivan get secret postgres-secreto -o jsonpath='{.data.POSTGRES_PASSWORD}'   # Y2xhdmUx
```

`Y2xhdmUx` es `clave1` en base64: un Secret está codificado, no cifrado. En la definición de los pods, PHP recibe `BBDD_USUARIO` y `BBDD_CLAVE` como referencias (`secretKeyRef: postgres-secreto / POSTGRES_USER` y `POSTGRES_PASSWORD`), no como valores.

**7. Persistencia:** se borran los pods de PostgreSQL y de Elasticsearch, y sus Deployments crean otros.

```bash
kubectl -n ivan delete pod -l 'app in (postgres,elasticsearch)'
kubectl -n ivan wait --for=condition=Ready pod -l 'app in (postgres,elasticsearch)' --timeout=5m
kubectl -n ivan logs deploy/postgres | grep 'Skipping initialization'
kubectl -n ivan exec deploy/elasticsearch -c elasticsearch -- curl -s "localhost:9200/_cluster/health?wait_for_status=yellow&timeout=5m"
```

- Se espera con `kubectl wait`, y no con `kubectl rollout status`: al borrar un pod, el Deployment no cambia, y `rollout status` puede dar la espera por terminada antes de que el pod nuevo esté listo (pasó al probarlo en casa: la tabla salió vacía).
- Al arrancar, Elasticsearch tarda en volver a abrir sus índices (en casa, hasta 2 minutos). Hasta que el último comando dice `"status":"yellow"`, el índice de Apache puede salir en `red`, y Fluentd guarda los logs nuevos y los reenvía después (en su log, `failed to flush the buffer` y luego `retry succeeded`). Kibana puede tardar un minuto más en volver: mientras, responde «Kibana server is not ready yet».
- Después, la tabla sigue en http://localhost:9092, y los logs de antes y el *data view* siguen en Kibana.
- Probado en casa borrando a la vez los pods de PostgreSQL, Elasticsearch, Fluentd y Apache, y también solo los de PostgreSQL y Elasticsearch: todo volvió solo, sin perder ni duplicar ninguna línea. En clase (02/12/2026), con peticiones lanzadas mientras Elasticsearch arrancaba: listos en 23 segundos, y Fluentd reenvió las líneas (`retry succeeded`) sin perder ni duplicar ninguna.

**Capturas:** el profesor no las pide. Si hicieran falta: la terminal con `kubectl get all,pv,pvc,secret,configmap -n ivan`, el navegador en http://localhost:9092 con la tabla, y Kibana → Discover con el *data view* `apache-*`.

## 5. Parar y limpiar

**Borrar lo desplegado** (el cluster se queda):

```bash
kubectl delete -f ivan-k8s.yaml        # los 21 objetos: el namespace ivan con todo lo que tiene, y los dos PV
./levantar.sh                          # lo vuelve a desplegar (o: kubectl apply -f ivan-k8s.yaml)
```

- Si el nodo estaba parado, antes del `delete`: `docker start ivan-control-plane`, y esperar a que `kubectl get nodes` conteste (unos 40 segundos en casa).
- El `delete` espera a que todo desaparezca: en casa (05/12/2026), 70 segundos, con código 0. Después, `kubectl get ns ivan` da `NotFound`.
- Los datos siguen en el nodo: los PV apuntan a sus carpetas, `/data/postgres-ivan` y `/data/elasticsearch-ivan`, y al volver a desplegar la tabla, los logs y el *data view* de Kibana siguen ahí (es la persistencia que pide el enunciado). El log de postgres dice `Skipping initialization`.
- **Para empezar también con los datos vacíos:** entre las dos órdenes, `docker exec ivan-control-plane rm -rf /data/postgres-ivan /data/elasticsearch-ivan /var/lib/fluentd-ivan`. Así PostgreSQL vuelve a ejecutar `Productos.sql`. `/var/lib/fluentd-ivan` guarda hasta dónde ha leído Fluentd cada archivo de log.

**Borrar el cluster entero:**

```bash
kind delete cluster --name ivan        # el cluster, y con él todos los datos
./levantar.sh                          # lo crea otra vez y lo despliega todo
```
- **Después de reiniciar el PC:**
  - El nodo de kind es un contenedor de Docker (`ivan-control-plane`), con la política de reinicio `on-failure`, y kind no garantiza que vuelva solo. Si `docker ps` no lo muestra, se arranca con `docker start ivan-control-plane`.
  - Probado en clase (04/11) con `docker stop` y `docker start` del nodo, y también tras un reinicio real del PC (06/11), con los cuatro primeros pods: la API volvió en segundos, los pods se reiniciaron solos y los datos seguían. Con los siete pods (clase, 02/12/2026), después de `docker start`: el nodo `Ready` a los 7 segundos, los siete pods listos a los 49 y la app con HTTP 200 a los 51.
  - Durante el primer medio minuto, la app puede dar **HTTP 500**, con `AH00898: DNS lookup failure for: php` en `kubectl -n ivan logs deploy/apache`. Es el DNS del cluster (CoreDNS), que todavía está arrancando: basta con esperar a que `kubectl -n kube-system get pods` lo muestre todo `1/1`.
  - Si el cluster no vuelve a estar `Ready`, se borra con `kind delete cluster --name ivan` y se crea de nuevo. Los datos se pierden.

## 6. Decisiones

- **kind, el cluster que sugiere el enunciado,** con la imagen del nodo fijada en [`kind-ivan.yaml`](kind-ivan.yaml): `kindest/node:v1.37.0` con su sha256, la de kind v0.33.0. Así cualquier PC crea el mismo cluster. kubectl v1.37.2 es de la misma versión de Kubernetes.
- **El userns-remap del Docker del aula no estorba:** kind lo detecta y arranca el contenedor del nodo con `--userns=host` (comprobado con `docker inspect`: `UsernsMode=host`).
- **Imágenes en Docker Hub, públicas y con etiquetas fijas** (`1.1` para PHP y Apache, que con la app del profesor sustituyen a las `1.0`, y `1.0` para Fluentd):
  - Funcionan en cualquier cluster, sin construir nada después del `git clone`.
  - Con `latest`, Kubernetes las descargaría cada vez que crea un pod (`imagePullPolicy: Always`); con una etiqueta fija, solo la primera.
  - No llevan ninguna contraseña: la reciben del Secret al arrancar.
  - La otra forma, `kind load docker-image`, solo sirve para kind y obliga a construir las imágenes en cada PC antes de desplegar. Se usa solo para probarlas antes de subirlas.
- **Los Services se llaman como los servicios del compose** (`postgres`, `php`, `elasticsearch`). Apache apunta a `php:9000`, la app a `postgres` y Fluentd y Kibana a `elasticsearch:9200`, y dentro del namespace Kubernetes resuelve esos nombres por DNS. Por eso las imágenes de la parte 5 sirven sin cambios.
- **El Secret, dentro del YAML con `stringData`:** basta un `kubectl apply` para desplegarlo todo. La contraseña es la que fija el enunciado, y ya está en la parte 5. Si no se quisiera en el repositorio, se quitaría el Secret del archivo y se crearía antes, a mano, con `kubectl -n ivan create secret generic postgres-secreto --from-literal=POSTGRES_USER=root --from-literal=POSTGRES_PASSWORD=… --from-literal=POSTGRES_DB=ivan`.
- **El ConfigMap `scriptinicial` es el `Productos.sql` de la parte 5** (el del ejemplo del profesor, con la columna `foto`), sin la línea `ALTER ROLE root WITH LOGIN PASSWORD 'clave1'` del ejemplo del enunciado. Un ConfigMap no es secreto, y con esa línea la contraseña quedaría fuera del Secret. No hace falta: con `POSTGRES_USER` y `POSTGRES_PASSWORD`, la imagen ya crea root con esa clave.
- **PHP recibe las variables que lee la app del profesor:** `BBDD_CADENA_CONEXION` (`pgsql:host=postgres;port=5432;dbname=ivan`), `BBDD_USUARIO` y `BBDD_CLAVE`, las dos últimas del Secret.
- **PV explícitos con `hostPath` y `storageClassName: manual`:** se ve en el archivo qué volumen se usa y dónde están los datos. `manual` hace que cada PVC se enlace a un PV del archivo y no a uno nuevo de la StorageClass por defecto de kind (`standard`), y **`volumeName`** fija a cuál: los dos PV son `manual` y de 1Gi, y sin él PostgreSQL podría quedarse con el de Elasticsearch. Con `persistentVolumeReclaimPolicy: Retain`, borrar el PVC no borra los datos.
- **PostgreSQL:**
  - **`PGDATA` en una subcarpeta (`/var/lib/postgresql/data/pgdata`):** PostgreSQL no inicializa en una carpeta que no esté vacía, por ejemplo si un disco trae `lost+found`. La subcarpeta lo evita con cualquier tipo de volumen.
  - **`strategy: Recreate`:** al actualizar, el pod viejo se para antes de arrancar el nuevo. Con la estrategia por defecto habría un momento con dos PostgreSQL sobre los mismos datos. Lo mismo en Elasticsearch.
  - **`readinessProbe` con `pg_isready`:** el Service solo le manda conexiones cuando acepta conexiones por la red. Mientras ejecuta `Productos.sql`, solo escucha en un socket local. Es lo mismo que el `healthcheck` de la parte 5.
- **Fluentd, un DaemonSet que lee los logs del nodo:**
  - En Kubernetes no existe el driver de logging `fluentd` de Docker de la parte 5. El nodo guarda en un archivo lo que escribe cada contenedor (`/var/log/containers/<pod>_<namespace>_<contenedor>-<id>.log`), y Fluentd lo lee con `@type tail`, solo los de Apache. Es la forma habitual en Kubernetes.
  - Un DaemonSet pone un pod de Fluentd en cada nodo, porque cada nodo guarda los logs de sus contenedores. En kind, hay uno.
  - Monta `/var/log` del nodo, solo lectura, y se ejecuta como root, porque esos archivos solo los puede leer root. La imagen es la de la parte 5, por su plugin de Elasticsearch; su configuración va en el ConfigMap `fluentd-config`, que sustituye a la `fluent.conf` de la imagen.
  - Cada línea viene en el formato del runtime del nodo (CRI): `hora stdout|stderr F línea`. Un `<parse>` con una expresión regular la separa en `@timestamp`, `stream` y `log`.
  - `read_from_head` lee cada archivo nuevo desde el principio (no se pierden los mensajes de arranque de Apache), y el `pos_file` en una carpeta del nodo (`/var/lib/fluentd-ivan`) recuerda hasta dónde ha leído: si el pod de Fluentd se reinicia, no repite líneas.
  - **Espera a Elasticsearch con un initContainer**, como el `depends_on` con `service_healthy` de la parte 5. Sin él, al probarlo en casa, el plugin no encontraba Elasticsearch al arrancar y Fluentd se caía y volvía a arrancar cada segundo durante casi tres minutos, con miles de líneas de error. El initContainer usa la misma imagen (Ruby ya viene en ella, así no se descarga otra) y pregunta cada 3 segundos por `/_cluster/health`.
  - **Cada línea tiene un identificador propio:** el filtro `elasticsearch_genid` le pone uno único (aleatorio) al entrar en Fluentd, antes de guardarla en el buffer, y el plugin lo usa como `_id` del documento. Al probarlo en casa, Elasticsearch tardaba más de los 5 segundos que espera el plugin por defecto, el plugin reenviaba el bloque, y cada línea quedaba **dos veces**. Un reenvío lleva los mismos identificadores, así que sobrescribe el documento en vez de duplicarlo; además, `request_timeout` pasa a 30 segundos.
  - **El identificador no se calcula con el contenido de la línea.** Se probó así primero (`use_record_as_seed`), pero el plugin solo usa la hora en segundos: dos líneas idénticas del mismo segundo, como dos `GET /` seguidos desde la misma IP, daban el mismo `_id`, y Elasticsearch guardaba solo una (en clase, el 02/12/2026, se perdieron 5 de 12 líneas). Con el identificador aleatorio, 5 `GET /` lanzados a la vez son 5 documentos.
- **Elasticsearch, como en la parte 5:** un solo nodo, sin seguridad (`xpack.security.enabled: false`), `node.store.allow_mmap: false` (así el nodo no necesita `vm.max_map_count=262144`) y 512 MB de memoria para Java (`-Xms512m -Xmx512m`; hasta el 09/12/2026, 1 GB, como en la parte 5). Para los logs de la práctica sobra: así usa unos 1000 MB en total, y cabe en un worker de 2 GB.
  - Se ejecuta con el usuario 1000, y la carpeta del nodo la crea root: un initContainer, como root, se la da con `chown` antes de arrancar.
  - Un Deployment con `Recreate` y no un StatefulSet: con una sola réplica y un PV explícito, es lo mismo que PostgreSQL y más sencillo.
  - Service `ClusterIP`: en la parte 5 tampoco publicaba ningún puerto. Solo lo usan Fluentd y Kibana, desde dentro; para mirarlo, `kubectl exec` en su pod.
- **Kibana:** `ELASTICSEARCH_HOSTS: http://elasticsearch:9200`, y una `readinessProbe` a `/api/status`, que responde 503 hasta que su web funciona.
- **Memoria pedida y máxima para Elasticsearch y Kibana (`resources`, desde el 09/12/2026).**
  - **Por qué:** se probó en un cluster kubeadm con workers de 2 GB, con 1 GB de heap y sin `resources`. Elasticsearch dejó sin memoria a su worker, y el nodo entero se colgó: `NotReady`, sin contestar ni por `ssh`. Kubernetes movió sus pods al otro worker.
  - **Sin `requests`,** el planificador no sabe cuánta memoria necesita cada pod y los reparte por número. **Sin `limits`,** nadie para al contenedor que se pasa.
  - **Ahora piden 1 GiB.** El planificador solo los pone en un nodo con esa memoria libre, y en workers de 2 GB no caben juntos.
  - **Su máximo es 1,5 GiB en Elasticsearch y 1,25 GiB en Kibana.** Si se pasan, Kubernetes reinicia ese contenedor, sin tocar el nodo.
    - Elasticsearch usa unos 1000 MB en un worker de 2 CPUs y unos 1100 en kind. Parte de la diferencia es que el nodo de kind ve todas las CPU del PC, y Elasticsearch prepara sus grupos de hilos según las CPU que ve.
    - Con 1,25 GiB, en kind le quedaban solo unos 240 MB de margen. Kibana usa unos 700 MB.
  - **En kind no cambia nada:** el nodo tiene la RAM del PC.
- **Un Deployment por contenedor,** como recomienda el profesor: la base de datos y la aplicación nunca en el mismo pod.
- **NodePort para Adminer, Apache y Kibana, ClusterIP para PHP, PostgreSQL y Elasticsearch:** se mantiene lo de la parte 5, donde solo se publicaban Adminer, Apache y Kibana (Fluentd y Elasticsearch, solo en `127.0.0.1`: el 24224 para el Docker del propio PC, que aquí no hace falta porque Fluentd no recibe nada por la red, y el 9200 para comprobar los índices, que aquí se abre cuando hace falta con `kubectl port-forward`). En un cluster de varias máquinas, los NodePort 30091, 30092 y 30601 responden en la IP de cualquier nodo.
- **Los puertos en el PC, con `extraPortMappings` de kind:** el nodo de kind es un contenedor de Docker, y sus NodePort no se ven desde el PC. `kind-ivan.yaml` le pide a Docker que publique el 9091, el 9092 y el 5601 del PC hacia los NodePort 30091, 30092 y 30601 del nodo, los mismos puertos que en la parte 5. Así se entra con http://localhost:9092 sin dejar abiertos cuatro `kubectl port-forward` (hasta el 04/12/2026 se hacía así). Solo se aplica al crear el cluster.
- **Un script, `levantar.sh`, porque ninguna herramienta hace las dos cosas:** kind crea el cluster pero no despliega nada, y kubectl despliega pero no crea el cluster. El script son esas dos órdenes y la espera, para levantar la parte con un solo comando, como `docker compose up` en la parte 5. `set -euo pipefail` lo para en la primera orden que falle. Si el cluster ya existe, se salta `kind create cluster` y solo despliega, así sirve tanto desde cero como después de borrar solo lo desplegado (`kubectl delete -f`).
  - **Si no hay kind (desde el 09/12/2026),** por ejemplo dentro del master de otro cluster, no crea nada.
    - Comprueba que kubectl llega al cluster (`kubectl get nodes`), despliega y espera.
    - Al terminar, escribe las direcciones con la IP del nodo donde está Apache. Vale la de cualquier nodo, por ser NodePort.
    - Antes, sin kind se paraba en `kind create cluster` con `kind: command not found`.
  - **La espera nombra los seis Deployments en lugar de usar `--all` (desde el 09/12/2026).** Con `--all` esperaría también a cualquier otro Deployment del namespace `ivan`, y en otro cluster puede haberlos.
- **La espera es `kubectl wait --for=condition=Available`, no `kubectl rollout status`:** cada Deployment tiene un plazo (`progressDeadlineSeconds`, 600 segundos por defecto), y si en ese tiempo no queda listo, Kubernetes lo marca `ProgressDeadlineExceeded` y `rollout status` termina con error al momento, aunque se le haya dado `--timeout=20m`. Kubernetes sigue intentándolo después: solo es la espera la que se rinde. Pasó en casa (05/12/2026), creando el cluster desde cero con las descargas de Docker Hub muy lentas (la imagen de PHP tardó más de 12 minutos): el script acabó con error y PostgreSQL y PHP arrancaron un rato después. `kubectl wait` solo mira si el Deployment está disponible y espera de verdad hasta los 20 minutos. Para Fluentd, que es un DaemonSet y no tiene ese plazo, sigue `rollout status`.
- **El código va dentro de las imágenes, no en un volumen,** como recomienda el enunciado.
- **El disco de casa es lento para Elasticsearch:** en Docker Desktop, cada escritura sincronizada (`fsync`) tardaba unos 180 ms (medido con `dd … oflag=dsync` dentro del nodo), y Elasticsearch llegó a tardar 47 segundos en guardar su estado. Por eso, en casa, Kibana tarda unos minutos en su primer arranque y los índices tardan en volver a abrirse tras reiniciar Elasticsearch. No cambia nada del archivo: solo hay que esperar.

[Volver al índice](../README.md)
