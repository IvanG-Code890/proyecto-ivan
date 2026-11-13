# Proyecto de despliegue: Vagrant, Terraform, Ansible, Docker y Kubernetes

Parte 1 del proyecto. Autor: **Ivan Gastineau Laine**.

Donde el enunciado pide el nombre del alumno, las máquinas, los contenedores, las imágenes y los usuarios usan `ivan`, en minúsculas, porque Docker y Kubernetes no admiten mayúsculas en los nombres. El nombre completo aparece en las páginas HTML.

Este repositorio es la entrega completa. Cada parte tiene su carpeta y su `README.md`, que explica qué requisitos cumple y en qué archivo, cómo se levanta, cómo se comprueba y cómo se para, tanto en casa (Windows) como en clase (Linux MAX).

## Índice

| Parte | Carpeta | Qué hace | Puntos | Estado |
| --- | --- | --- | --- | --- |
| 1 | [1-vagrant](1-vagrant/README.md) | Tres VMs `ubuntu/focal64` con Vagrant: BBDDivan, WEB0ivan y WEB1ivan | 1 | Hecha |
| 2 | [2-terraform](2-terraform/README.md) | Tres máquinas Linux con Terraform en Proxmox: BBDDivan, WEB2ivan y WEB3ivan | 1 | Hecha |
| 3 | [3-ansible](3-ansible/README.md) | Playbook sobre WEB0ivan y WEB1ivan: usuario `ivan`, nginx en lugar de apache2 y `ejemplo.html` | 1 | Hecha |
| 4 | [4-balanceador](4-balanceador/README.md) | Balanceador nginx delante de un Apache (`ivan1`) y un nginx (`ivan2`) con Docker Compose | 1 | Hecha |
| 5 | [5-efk-php](5-efk-php/README.md) | Siete contenedores: PostgreSQL, Adminer, Apache, PHP, Fluentd, Elasticsearch y Kibana | 2 | Hecha |
| 6 | [6-kubernetes](6-kubernetes/README.md) | PostgreSQL, Adminer, Apache y PHP en Kubernetes, con volúmenes persistentes y secretos | 2 | Hecha |
| 7 | [7-cluster](7-cluster/README.md) | Cluster Kubernetes de tres VMs con Vagrant y kubeadm, con el usuario `ivan` en Linux y en Kubernetes | 2 | Hecha |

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
| Partes 1 y 3: tres VMs de Vagrant | 5 GB |
| Parte 4: tres contenedores | Menos de 0,5 GB |
| Parte 5: siete contenedores (Elasticsearch y Kibana son los que más ocupan) | 3–4 GB |
| Parte 6: Kubernetes con cuatro pods | 2–3 GB |
| Parte 7: tres VMs del cluster | 7 GB |

## Requisitos

**Equipo:** virtualización activada en la BIOS (Intel VT-x o AMD-V), 16 GB de RAM o más y espacio en disco para las VMs y las imágenes de Docker.

**Software.** Son las versiones con las que se ha probado en casa; las del aula se anotarán al probarlo allí.

| Herramienta | Partes | Versión probada en casa |
| --- | --- | --- |
| git | Todas | 2.43.0 |
| VirtualBox | 1, 3 y 7 | 7.2.14 |
| Vagrant | 1, 3 y 7 | 2.4.9 |
| Terraform | 2 | 1.16.5 |
| Ansible (ansible-core) | 3 | 2.16.3 |
| Docker Engine | 4, 5 y 6 | 28.5.1 |
| Docker Compose | 4 y 5 | 2.40.2 |
| kubectl | 6 | 1.37.2 (en clase) |
| Cluster Kubernetes local | 6 | kind 0.33.0, con Kubernetes 1.37.0 (en clase) |
| Cluster Kubernetes en VMs | 7 | kubeadm 1.37.2 en `ubuntu/jammy64` 20241002.0.0, con containerd 2.4.2 y Flannel 0.28.10 (en clase) |

**Cuentas:** Docker Hub, para las imágenes de la parte 6 y para el `docker login` en clase, y un token de la API del Proxmox del aula para la parte 2. Ninguna credencial está en el repositorio: se configuran en la terminal de cada PC.

## Casa (Windows) y clase (Linux MAX)

En casa todo se ha desarrollado en Windows 11 con WSL 2 (Ubuntu 24.04). El objetivo es que funcione igual en un PC del aula con Linux MAX tras un `git clone`, sin tocar ningún archivo. Lo que cambia es desde dónde se lanza cada herramienta:

| Pieza | En casa (Windows 11 + WSL) | En clase (Linux MAX) |
| --- | --- | --- |
| Vagrant y VirtualBox | Instalados en Windows. Desde WSL se lanzan con `powershell.exe -Command "vagrant up"` dentro de la carpeta de la parte. VirtualBox comparte el hipervisor de Windows con WSL 2 y va más lento. | `vagrant up` desde la terminal, dentro de la carpeta de la parte. VirtualBox nativo. |
| Docker y Compose | Docker Desktop con integración en WSL: `docker compose`, sin `sudo`. | Docker Engine: puede necesitar `sudo`, y Compose puede ser `docker-compose`, con guion. Los README dan las dos formas. |
| Kubernetes (parte 6) | kind, que funciona con Docker Desktop, desde Ubuntu (WSL). | kind, con kubectl y kind instalados en `~/.local/bin`, sin `sudo`. En los dos sitios, las imágenes se descargan de Docker Hub y se entra con `kubectl port-forward`. |
| Ansible (parte 3) | ansible-core 2.16, el de Ubuntu 24.04. | ansible-core 2.17 en pcciberA-09, que funciona. La 2.20 o posterior ya no gestiona las VMs `focal`, que llevan Python 3.8: en ese caso, la parte 3 explica cómo usar una versión anterior en un entorno virtual. |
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
4. Si los PC conservan los datos entre días, adelanta las descargas grandes: `vagrant box add ubuntu/focal64 --box-version 20240821.0.1 --provider virtualbox` para las partes 1 y 3, `vagrant box add ubuntu/jammy64 --box-version 20241002.0.0 --provider virtualbox` para la 7, y `docker compose pull` y `docker compose build` en las carpetas de las partes 4 y 5.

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
