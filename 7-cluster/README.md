# Parte 7 — Aplicación en un cluster Kubernetes de tres VMs de Proxmox (2 puntos)

**Estado:** hecha y comprobada en clase (pcciberA-09, 27/11/2026). Desde el 04/12/2026 se levanta con un solo comando (`terraform apply` lanza Ansible).

El despliegue está automatizado en **un solo comando, `terraform apply`**:

1. **Terraform** ([`terraform/`](terraform/)) crea en el Proxmox tres máquinas virtuales Ubuntu 22.04 con el usuario `ivan`, y escribe el inventario de Ansible.
2. En cuanto las VMs existen, el mismo `terraform apply` lanza **Ansible** ([`ansible/cluster.yml`](ansible/cluster.yml)), que instala Kubernetes con **kubeadm** en las tres, crea el cluster (un master y dos workers) y despliega la aplicación: un **nginx** con un `index.html` que muestra «Ivan Gastineau Laine».

| VM (Proxmox) | ID | IP | RAM | CPUs | Disco | Papel |
| --- | --- | --- | --- | --- | --- | --- |
| `k8s-master-ivan` | 301 | 172.16.90.171 | 3072 MB | 2 | 20 GB | Plano de control: API server, etcd, scheduler, controller-manager y CoreDNS |
| `k8s-worker1-ivan` | 302 | 172.16.90.172 | 2048 MB | 2 | 20 GB | Worker: ejecuta los pods de la aplicación |
| `k8s-worker2-ivan` | 303 | 172.16.90.173 | 2048 MB | 2 | 20 GB | Worker: ejecuta los pods de la aplicación |

```text
terraform apply  (7-cluster/terraform)
   ├── 3 VMs clonadas de la plantilla 500, con cloud-init: IP fija, hostname y usuario ivan con la clave SSH
   ├── ../ansible/hosts  (inventario: grupos master y workers)
   └── lanza Ansible (terraform_data con local-exec):
       ansible-playbook -i hosts cluster.yml  (7-cluster/ansible)
         1. los tres nodos:  espera al primer arranque de Ubuntu; sin swap, módulos y sysctl, containerd,
                             kubelet/kubeadm/kubectl (versiones fijadas)
         2. master:          kubeadm init ── kubectl para ivan ── Flannel (red de pods)
         3. workers:         piden al master la orden de unión ── kubeadm join
         4. master:          kubectl apply -f app-ivan.yaml  (namespace, ConfigMap, Deployment y Service)
         5. desde el PC:     la página por http://IP-de-cada-nodo:30080
         6. master:          resumen: kubectl get nodes y los pods de la aplicación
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
| 3 máquinas virtuales en Proxmox | [`terraform/main.tf`](terraform/main.tf): `local.nodos`, con un recurso `proxmox_virtual_environment_vm` por nodo (IDs 301 a 303) |
| Creadas con el usuario `ivan` | `user_account` del bloque `initialization` (cloud-init de Proxmox): usuario `ivan` con la clave SSH, sin contraseña y con sudo |
| Terraform crea las máquinas | [`terraform/`](terraform/): `main.tf`, `variables.tf`, `outputs.tf` y la plantilla del inventario `inventario.tftpl` |
| Ansible instala y crea el cluster Kubernetes | [`ansible/cluster.yml`](ansible/cluster.yml), bloques 1 a 3: containerd y kubeadm en los tres nodos, `kubeadm init` en el master y `kubeadm join` en los workers. Versiones en [`ansible/variables.yml`](ansible/variables.yml) |
| Una aplicación sencilla: un servidor web con un `index.html` que muestra el nombre | [`ansible/app-ivan.yaml`](ansible/app-ivan.yaml): nginx con la página en un ConfigMap y un Service NodePort en el 30080. La despliega el bloque 4 del playbook, y el bloque 5 comprueba desde el PC que la página sale |

## 2. Requisitos

- **El Proxmox de clase encendido**, el de la VM de VMware de pcciberA-09. Cómo encenderlo y apagarlo, y el `sudo chmod a+rw /dev/vmnet8` que necesita después de cada arranque del PC, están en la [parte 2](../2-terraform/README.md). Sin Proxmox, esta parte no se puede probar en casa.
- **En el Proxmox:**
  - la plantilla 500 (Ubuntu 22.04 con cloud-init) en el almacenamiento `almacen1`;
  - libres los IDs 301 a 303 y las IP 172.16.90.171 a .173;
  - unos 7 GB de RAM libres para las tres VMs. Con la VM de VMware en 8 CPUs y 20 GB (Proxmox ve 19,5), caben junto con las de la parte 2: comprobado el 02/12/2026, con las nueve VMs encendidas.
- **El token de la API del Proxmox** en `terraform/terraform.tfvars`, como en la parte 2. No está en el repositorio:

  ```bash
  cd 7-cluster/terraform
  cp terraform.tfvars.example terraform.tfvars && chmod 600 terraform.tfvars   # y se pone el token
  ```

- **Una clave SSH** en `~/.ssh/id_rsa` y `~/.ssh/id_rsa.pub`: Terraform mete la pública en el usuario `ivan`, y Ansible entra con la privada. Si no hay ninguna: `ssh-keygen -t rsa -b 4096`.
- **Terraform** 1.5 o posterior (probado con la 1.15.5) y **Ansible** (ansible-core 2.16 o posterior; probado con la 2.17.14). El playbook solo usa módulos `ansible.builtin`: no hace falta instalar colecciones.
- **Internet en las VMs** (por la puerta de enlace 172.16.90.2): descargan containerd de download.docker.com, Kubernetes de pkgs.k8s.io y registry.k8s.io, Flannel de ghcr.io y nginx de Docker Hub (una descarga por worker).

## 3. Levantar

```bash
cd 7-cluster/terraform
terraform init                 # solo la primera vez: descarga los providers bpg/proxmox 0.116.0 y hashicorp/local 2.9.1
terraform apply                # responder "yes": crea las 3 VMs, escribe ../ansible/hosts y lanza el playbook
```

- Unos 8-10 minutos en total. Clonar y arrancar las tres VMs lleva menos de un minuto; el resto es el playbook, cuya salida sale dentro de la de Terraform, con cada línea precedida de `terraform_data.cluster (local-exec):`.
- El playbook espera a que las VMs acepten SSH, a que cloud-init termine y a que Ubuntu acabe sus actualizaciones automáticas del primer arranque. Después instala todo.
- Termina con un resumen del cluster (los nodos y los pods de la aplicación) y Terraform enseña las direcciones de la aplicación (`aplicacion`).
- **Si el playbook falla,** `terraform apply` termina en error y deja el paso marcado para repetirlo: otro `terraform apply` vuelve a lanzar solo el playbook, sin tocar las VMs.
- **A mano también se puede,** por ejemplo para enseñar que es repetible: `cd ../ansible && ANSIBLE_NOCOWS=1 ansible-playbook -i hosts cluster.yml` (la segunda vez, `changed=0` en los tres nodos). `ANSIBLE_NOCOWS=1` quita las vacas que dibuja Ansible si en el PC está `cowsay`; cuando lo lanza Terraform, ya va puesto.

## 4. Comprobar

**El playbook (clase, 27/11/2026).** La primera ejecución tardó 5 minutos y medio, contando desde que Terraform terminó: unos 4 se van en esperar a que las VMs arranquen y cloud-init actualice los paquetes, y el último minuto es `kubeadm init`, los dos `join` y la aplicación. Termina comprobando la página desde el PC:

```text
TASK [Mostrar el resultado]
ok: [k8s-master-ivan]  => { "msg": "http://172.16.90.171:30080/ responde HTTP 200 con «Ivan Gastineau Laine»" }
ok: [k8s-worker1-ivan] => { "msg": "http://172.16.90.172:30080/ responde HTTP 200 con «Ivan Gastineau Laine»" }
ok: [k8s-worker2-ivan] => { "msg": "http://172.16.90.173:30080/ responde HTTP 200 con «Ivan Gastineau Laine»" }
```

La segunda ejecución tardó 20 segundos y no cambió nada (el resumen, con las esperas del principio y el resumen final que se añadieron el 04/12, en casa el 05/12/2026):

```text
PLAY RECAP
k8s-master-ivan   : ok=33  changed=0  unreachable=0  failed=0  skipped=3
k8s-worker1-ivan  : ok=24  changed=0  unreachable=0  failed=0  skipped=5
k8s-worker2-ivan  : ok=24  changed=0  unreachable=0  failed=0  skipped=5
```

La primera vez, desde cero, salen más `ok` y muchos `changed` (en casa, el 05/12: `ok=36/29/29`, `changed=18/14/14`): es cuando se instala todo.

**Terraform:** `terraform apply` creó las tres VMs en 47 segundos, y después `terraform plan` dice `No changes. Your infrastructure matches the configuration.`

**La aplicación, en el navegador:** http://172.16.90.171:30080, http://172.16.90.172:30080 o http://172.16.90.173:30080. Las tres muestran «Ivan Gastineau Laine». Desde la terminal:

```bash
curl -s http://172.16.90.172:30080/ | grep h1        # <h1>Ivan Gastineau Laine</h1>
```

**El cluster, como `ivan` en el master:**

```bash
ssh ivan@172.16.90.171 kubectl get nodes -o wide
ssh ivan@172.16.90.171 kubectl get pods -A -o wide
ssh ivan@172.16.90.171 kubectl -n ivan get deploy,pods,svc -o wide
```

- Los tres nodos `Ready`, con `v1.37.2`, su IP 172.16.90.17x como `INTERNAL-IP`, Ubuntu 22.04.5 y `containerd://2.4.2`.
- 14 pods `Running`: los 6 del plano de control y CoreDNS en el master, Flannel y kube-proxy en los tres nodos, y los 2 de `web-ivan`, uno en cada worker.
- `deployment.apps/web-ivan 2/2` y `service/web-ivan NodePort 80:30080/TCP`.
- Si sale `bash: warning: setlocale: LC_ALL: cannot change locale (es_ES.UTF-8)`, es inofensivo: ssh pasa a la VM el idioma del PC. Se quita poniendo `LC_ALL=C.UTF-8` delante de `ssh`.

**El usuario `ivan` en los tres nodos:**

```bash
for ip in 171 172 173; do ssh ivan@172.16.90.$ip 'hostname; id ivan; sudo -n true && echo "sudo: sí"; df -h /'; done
```

Salió `uid=1001(ivan)`, `sudo: sí` y un disco de 20 GB con un 18-21 % usado.

**En la web de Proxmox** (https://172.16.90.200:8006, nodo `pve`): las VMs 301, 302 y 303 en marcha, con las etiquetas `ivan`, `parte7` y `master` o `workers`. Con ellas y las seis VMs de 1 GB que ya había, el Proxmox usaba 14,2 GB de 23,4 (27/11/2026, con la VM de VMware en 24 GB; desde entonces tiene 20).

**Capturas** (el enunciado no las pide en esta parte): el navegador con la página y la salida de `kubectl get nodes`.

**Otro, visto el 04/12/2026 al crearlo todo desde cero:** en el master, las actualizaciones automáticas de Ubuntu (`unattended-upgrades`) cogieron apt en el primer arranque, a la vez que cloud-init, y cloud-init terminó con `status: error` (`Could not get APT lock`). El usuario, la red y la clave ya estaban puestos, así que el playbook acepta ese error de cloud-init y espera a que terminen `apt-daily` y `apt-daily-upgrade` antes de instalar nada.

**Un detalle visto al probarlo:** en la primera ejecución, la comprobación de la página falló porque se lanzó en el mismo instante en que los pods quedaron listos. Mientras un Service no tiene pods listos, kube-proxy rechaza las conexiones a su NodePort («Conexión rehusada»), y tarda unos segundos en cambiar esa regla. Unos segundos después, los tres nodos respondían. Por eso la tarea reintenta hasta 10 veces, cada 3 segundos. El reintento se comprobó aparte, con la misma tarea contra un puerto que empezaba a escuchar a los 7 segundos: tres intentos rechazados (`FAILED - RETRYING`) y el cuarto bien.

## 5. Parar y limpiar

**Apagar sin borrar nada:** se apaga el Proxmox desde su web (nodo `pve` → *Shutdown*), como en la [parte 2](../2-terraform/README.md#5-parar-y-limpiar). Las VMs del cluster se apagan con él y, al volver a encenderlo, arrancan solas con el cluster dentro.

**Borrar el cluster** (las tres VMs y sus discos):

```bash
cd 7-cluster/terraform
terraform destroy              # responder "yes"; también borra ../ansible/hosts
```

Para volver a tenerlo, `terraform apply` otra vez: crea las VMs y lanza el playbook.

**Borrar solo la aplicación** (el cluster y las VMs se quedan):

```bash
ssh ivan@172.16.90.171 kubectl delete -f app-ivan.yaml   # el namespace ivan y lo que tiene (unos 10 segundos)
cd 7-cluster/ansible
ansible-playbook -i hosts cluster.yml                     # la vuelve a desplegar; lo demás ya está hecho y no cambia
```

- `app-ivan.yaml` está también en la carpeta de `ivan` del master: el playbook deja allí una copia antes de aplicarlo.
- `terraform apply` no sirve para esto: si las VMs no cambian, no vuelve a lanzar el playbook.
- Probado en casa (05/12/2026): el `delete`, 7 segundos; el playbook, 35 segundos, con `changed=1` en el master (solo la tarea que aplica la aplicación) y `changed=0` en los workers, y la página otra vez con HTTP 200 en los tres nodos.

## 6. Decisiones

- **Un solo comando, cada herramienta con su papel:** Terraform crea las VMs y Ansible las configura, como pide el enunciado, pero se lanza solo `terraform apply`: el recurso `terraform_data.cluster` lanza el playbook con un `local-exec` (el hermano del `remote-exec`, que en vez de entrar en la VM ejecuta la orden en el PC). Lo hace después de escribir el inventario (`depends_on`), y otra vez si un apply vuelve a crear alguna VM (`replace_triggered_by`). Si el playbook falla, el siguiente apply lo repite. Comprobado aparte en casa (04/12/2026) con una copia del mecanismo: lanza Ansible, no lo repite si no hay cambios, lo repite al recrear una VM y tras un fallo.
- **El inventario lo escribe Terraform** (`local_file` con la plantilla `inventario.tftpl`), así las IP y el usuario solo se escriben en un sitio (`local.nodos` en `main.tf`). No se sube al repositorio (`.gitignore`): lo genera cada `terraform apply`.
- **El mismo provider y la misma forma que la parte 2:** `bpg/proxmox` 0.116.0, clon completo de la plantilla 500, cloud-init de Proxmox para la red y el usuario, y el token fuera del repositorio.
- **El usuario `ivan`, el de cloud-init:** entra con la clave SSH, sin contraseña, y tiene sudo, que es lo que necesita Ansible para instalar. En el master tiene `kubectl` con la configuración de administrador del cluster (`~/.kube/config`, permisos 600); los bloques 2 a 4 del playbook lanzan `kubectl` como `ivan`.
- **El hostname es el nombre de la VM:** Proxmox se lo pasa a cloud-init, y Kubernetes lo usa como nombre del nodo. Por eso los nombres van en minúsculas.
- **Disco de 20 GB:** la plantilla trae 4,3 GB. El sistema ya ocupa la mitad, y el kubelet marca el nodo con `DiskPressure` si queda menos de un 10-15 % libre. Se agranda al clonar, en el mismo almacenamiento que la plantilla (`almacen1`).
- **CPU `host`:** la plantilla usa `qemu64`, un modelo genérico antiguo. Con `host`, las VMs ven la CPU real, y ninguna imagen de contenedor se encuentra con instrucciones que falten.
- **Versiones fijadas** en [`ansible/variables.yml`](ansible/variables.yml): Kubernetes 1.37.2 (paquetes 1.37.2-1.1, retenidos con `dpkg_selections`), containerd.io 2.4.2-4 del repositorio de Docker (el de Ubuntu no permite fijar la versión) y Flannel v0.28.10. nginx `1.30.6-alpine`, la misma que en la parte 4.
- **containerd con `SystemdCgroup = true`:** el `config.toml` del paquete desactiva CRI, que es lo que usa el kubelet. Se pone la configuración por defecto de containerd, con el driver de cgroups de systemd, el mismo que el kubelet.
- **El join sin archivos ni tokens guardados:** cada worker que aún no está en el cluster pide al master una orden de unión nueva (`kubeadm token create --print-join-command`, con `delegate_to`), y Ansible se la pasa en memoria. El token caduca a las 24 horas.
- **Repetible:** `kubeadm init` solo se lanza si no existe `admin.conf` (`creates`), el join solo si no existe `kubelet.conf`, y `kubectl apply` solo cuenta como cambio si crea o cambia algo. La segunda ejecución no cambia nada.
- **La página en un ConfigMap** y no en una imagen propia: todo queda en el repositorio y no depende de subir una imagen a Docker Hub. Si la página cambia, basta con volver a lanzar el playbook.
- **Dos réplicas, una en cada worker** (`topologySpreadConstraints`): si un worker se apaga, la página sigue saliendo por el otro. El master no ejecuta pods de aplicaciones (kubeadm le pone un *taint*).
- **NodePort 30080:** se entra por la IP de cualquiera de los tres nodos, también la del master, porque kube-proxy reenvía el puerto en todos.
- **Un solo interfaz de red por VM** (`vmbr0`): el kubelet anuncia esa IP (`--node-ip`, puesto explícitamente) y Flannel la usa sin más configuración. La versión anterior con Vagrant necesitaba `--iface`, porque cada VM tenía además la red NAT.
- **kubeadm y no k3s:** es el instalador oficial de Kubernetes, y el que se usó en la práctica de clase.
- **Historia:** esta parte se hizo primero con Vagrant (commit 50496b5). El enunciado nuevo pide Proxmox, Terraform y Ansible, y se rehízo el 27/11/2026.

[Volver al índice](../README.md)
