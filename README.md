# Proyecto de despliegue: Vagrant, Terraform, Ansible, Docker y Kubernetes

Parte 1 del proyecto. Autor: **Ivan Gastineau Laine**.

Donde el enunciado pide el nombre del alumno, las máquinas, los contenedores, las imágenes y los usuarios usan `ivan`, en minúsculas, porque Docker y Kubernetes no admiten mayúsculas en los nombres. El nombre completo aparece en las páginas HTML.

Este repositorio es la entrega completa. Cada parte tiene su carpeta y su `README.md`, que explica qué requisitos cumple y en qué archivo, cómo se levanta, cómo se comprueba y cómo se para, tanto en casa (Windows) como en clase (Linux MAX).

## Índice

| Parte | Carpeta | Qué hace | Puntos | Estado |
| --- | --- | --- | --- | --- |
| 1 | [1-vagrant](1-vagrant/README.md) | Tres VMs `ubuntu/focal64` con Vagrant: BBDDivan, WEB0ivan y WEB1ivan | 1 | Hecha |
| 2 | [2-terraform](2-terraform/README.md) | Tres máquinas Linux con Terraform en Proxmox: BBDDivan, WEB2ivan y WEB3ivan | 1 | Hecha |
| 3 | [3-ansible](3-ansible/README.md) | Playbook sobre WEB2ivan y WEB3ivan, las VMs de Terraform: usuario `ivan`, nginx en lugar de apache2 y `ejemplo.html` | 1 | Hecha |
| 4 | [4-balanceador](4-balanceador/README.md) | Balanceador nginx delante de un Apache (`ivan1`) y un nginx (`ivan2`) con Docker Compose | 1 | Hecha |
| 5 | [5-efk-php](5-efk-php/README.md) | Siete contenedores: PostgreSQL, Adminer, Apache, PHP, Fluentd, Elasticsearch y Kibana | 2 | Hecha |
| 6 | [6-kubernetes](6-kubernetes/README.md) | Los siete contenedores de la parte 5 en Kubernetes (kind), con volúmenes persistentes y secretos | 2 | Hecha |
| 7 | [7-cluster](7-cluster/README.md) | Cluster Kubernetes de tres VMs de Proxmox: Terraform las crea con el usuario `ivan`, Ansible instala Kubernetes (kubeadm) y despliega un nginx con el nombre del autor | 2 | Hecha |

## Cómo usar este repositorio

1. Clona el repositorio y entra en su carpeta:

   ```bash
   git clone https://github.com/IvanG-Code890/proyecto-ivan.git
   cd proyecto-ivan
   ```

2. Entra en la carpeta de la parte y sigue su `README.md`. Todos los comandos se lanzan desde esa carpeta.
3. Levanta **una parte cada vez** y para la anterior antes de seguir (`vagrant halt` o `docker compose down`): todas juntas no caben en memoria.

| Lo que está levantado | RAM aproximada |
| --- | --- |
| Parte 1: tres VMs de Vagrant | 5 GB |
| Partes 2 y 3: el Proxmox (VM de VMware) con sus VMs | Toda la RAM que se le asigne en VMware, porque la VM acaba ocupándola entera en el PC (20 GB en pcciberA-09, de los que Proxmox ve 19,5) |
| Parte 4: tres contenedores | Menos de 0,5 GB |
| Parte 5: siete contenedores (Elasticsearch y Kibana son los que más ocupan) | 3–4 GB |
| Parte 6: Kubernetes con siete pods (como en la parte 5, Elasticsearch y Kibana son los que más ocupan) | 4–5 GB |
| Parte 7: tres VMs más en el mismo Proxmox | 7 GB dentro del Proxmox: con las de la parte 2, usa entre 7 GB (recién encendido) y 14 GB de sus 19,5 |

### Un comando para levantar cada parte

Todo está automatizado: cada parte se crea desde cero con un solo comando, lanzado en su carpeta, sin pasos a mano. Lo que esos comandos no hacen solos (esperar a que Ubuntu termine su primer arranque, abrir puertos) está dentro de los archivos de cada parte.

| Parte | Levantar | Borrar | Tiempo desde cero |
| --- | --- | --- | --- |
| 1 | `vagrant up` | `vagrant destroy -f` | 5-8 min |
| 2 | `terraform apply` | `terraform destroy` | 3-4 min |
| 3 | `ansible-playbook -i hosts playbook.yml` | — (sus VMs son las de la parte 2) | 1-2 min |
| 4 | `docker compose up -d` | `docker compose down --rmi local` | 1-2 min |
| 5 | `docker compose up -d` | `docker compose down -v --rmi local` y `sudo rm -rf ~/datos-postgressql` | 3 min |
| 6 | `./levantar.sh` (crea el cluster kind si no existe y despliega con kubectl). En otro cluster, `kubectl apply -f ivan-k8s.yaml` desde su master (ver el README de la parte 6) | Lo desplegado: `kubectl delete -f ivan-k8s.yaml`. El cluster entero: `kind delete cluster --name ivan` | 2-3 min en clase |
| 7 | `terraform apply` (Terraform crea las VMs y lanza Ansible) | `terraform destroy` | 8-10 min |

En las partes 2 y 7, la primera vez en cada carpeta hace falta además `terraform init` y el token del Proxmox en `terraform.tfvars` (ver su README).

En la parte 7 también se puede borrar solo la aplicación, sin tocar el cluster: `ssh ivan@172.16.90.171 kubectl delete -f app-ivan.yaml`, y se vuelve a desplegar con `ansible-playbook -i hosts cluster.yml` en `7-cluster/ansible` (ver [su README](7-cluster/README.md#5-parar-y-limpiar)).

## Requisitos

**Equipo:** virtualización activada en la BIOS (Intel VT-x o AMD-V), 16 GB de RAM o más y espacio en disco para las VMs y las imágenes de Docker.

**Software.** Son las versiones con las que se ha probado cada parte: en pcciberA-09, el PC del aula donde se revisa la práctica, y la parte 6 también en casa (Windows 11 con WSL 2 y Ubuntu 24.04).

| Herramienta | Partes | En clase (pcciberA-09, Linux MAX) | En casa (solo la parte 6) |
| --- | --- | --- | --- |
| git | Todas | 2.34.1 | 2.43.0 |
| VirtualBox | 1 | 7.1.18 | — |
| Vagrant | 1 | 2.4.9 | — |
| Terraform | 2 y 7 | 1.15.5 | — |
| Ansible (ansible-core) | 3 y 7 | 2.17.14 | — |
| Docker Engine | 4, 5 y 6 | 29.5.2 | 28.5.1 (Docker Desktop) |
| Docker Compose | 4 y 5 | 5.1.4 | — |
| kubectl | 6 | 1.37.2 | 1.37.2 |
| Cluster Kubernetes local | 6 | kind 0.33.0, con Kubernetes 1.37.0 | kind 0.33.0, con Kubernetes 1.37.0 |
| Proxmox VE | 2, 3 y 7 | 9.2, en una VM de VMware Workstation | — |
| Cluster Kubernetes en VMs | 7 | kubeadm 1.37.2 en Ubuntu 22.04 (plantilla del Proxmox), con containerd 2.4.2 y Flannel 0.28.10 | — |

**Cuentas:** Docker Hub, para las imágenes de la parte 6 y para el `docker login` en clase, y un token de la API del Proxmox del aula para las partes 2 y 7. Ninguna credencial está en el repositorio: se configuran en la terminal de cada PC.

## Casa (Windows) y clase (Linux MAX)

En casa se trabaja en Windows 11 con WSL 2 (Ubuntu 24.04). El objetivo es que funcione igual en un PC del aula con Linux MAX tras un `git clone`, sin tocar ningún archivo. Lo que cambia es desde dónde se lanza cada herramienta:

| Pieza | En casa (Windows 11 + WSL) | En clase (Linux MAX) |
| --- | --- | --- |
| Vagrant y VirtualBox | Instalados en Windows. Desde WSL se lanzan con `powershell.exe -Command "vagrant up"` dentro de la carpeta de la parte. VirtualBox comparte el hipervisor de Windows con WSL 2 y va más lento; el 04/12/2026, con VirtualBox 7.2, la VM se quedó colgada al arrancar, así que la parte 1 se prueba en clase. | `vagrant up` desde la terminal, dentro de la carpeta de la parte. VirtualBox nativo. |
| Docker y Compose | Docker Desktop con integración en WSL: `docker compose`, sin `sudo`. | Docker Engine: puede necesitar `sudo`, y Compose puede ser `docker-compose`, con guion. Los README dan las dos formas. |
| Kubernetes (parte 6) | kind, que funciona con Docker Desktop, desde Ubuntu (WSL). | kind, con kubectl y kind instalados en `~/.local/bin`, sin `sudo`. En los dos sitios, las imágenes se descargan de Docker Hub y se entra por los puertos que kind abre en el PC (9091, 9092 y 5601). |
| Proxmox (partes 2, 3 y 7) | No hay Proxmox: estas tres partes solo se prueban en clase. | La VM de VMware de pcciberA-09, con Proxmox VE 9.2 (API en https://172.16.90.200:8006). Terraform y Ansible llegan a sus VMs por la red 172.16.90.0/24. |
| Ansible (partes 3 y 7) | ansible-core 2.16, el de Ubuntu 24.04. | ansible-core 2.17 en pcciberA-09. Las VMs del Proxmox son Ubuntu 22.04, con Python 3.10. |
| Datos de PostgreSQL (parte 5) | `$HOME/datos-postgressql` del usuario de WSL. | `$HOME/datos-postgressql` del usuario del aula. Si Compose se lanza con `sudo`, la carpeta puede acabar en la home de root. |
| Docker Hub | Descargas desde la IP de casa. | Toda el aula comparte IP y Docker Hub limita las descargas sin sesión. |
| Permisos de los archivos | Se crean legibles para todos. | Se crean sin lectura para otros usuarios (`umask 027`), y dentro de los contenedores nginx, Apache y PostgreSQL no podrían leerlos. Se arregla una vez por PC: paso 1 de la lista siguiente. |

### Antes de empezar en clase

1. Nada más clonar, abre la lectura del proyecto a todos los usuarios. Basta una vez por PC. Desde la raíz del repositorio:

   ```bash
   chmod -R o+rX . && find . -type d -exec setfacl -m d:o::rx {} +
   ```

   `chmod` da lectura a lo que ya existe (y paso a las carpetas). `setfacl` deja en cada carpeta una ACL por defecto, para que los archivos que se creen después nazcan ya con lectura para todos, aunque la `umask` del aula diga lo contrario. Si no está instalado: `sudo apt install acl`.
2. `docker login` con una cuenta de Docker Hub, antes de construir o levantar nada.
3. Una parte cada vez: para la anterior antes de levantar la siguiente.
4. Si los PC conservan los datos entre días, adelanta las descargas grandes: `vagrant box add ubuntu/focal64 --box-version 20240821.0.1 --provider virtualbox` para la parte 1, y `docker compose pull` y `docker compose build` en las carpetas de las partes 4 y 5.

## Estructura

```text
proyecto-ivan/
├── README.md          este índice
├── .gitignore         lo que nunca se sube: estado de las herramientas, claves y notas personales
├── .gitattributes     finales de línea LF fijados para cualquier PC
├── 1-vagrant/         parte 1
├── 2-terraform/       parte 2
├── 3-ansible/         parte 3
├── 4-balanceador/     parte 4
├── 5-efk-php/         parte 5
├── 6-kubernetes/      parte 6
└── 7-cluster/         parte 7
```
