# Parte 3 — Ansible: playbook sobre WEB2 y WEB3 (1 punto)

**Estado:** hecha y comprobada en clase (pcciberA-09).

Un playbook ([`playbook.yml`](playbook.yml)) con su inventario ([`hosts`](hosts)) configura WEB2ivan y WEB3ivan, las VMs que crea Terraform en el Proxmox en la [parte 2](../2-terraform/README.md). Crea el usuario `ivan`, cambia apache2 por nginx y publica [`ejemplo.html`](ejemplo.html).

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
| Playbook junto con el archivo `hosts`, en WEB2 y WEB3 (las máquinas de Terraform) | [`playbook.yml`](playbook.yml) y [`hosts`](hosts), grupo `[web]` con WEB2ivan (172.16.90.162) y WEB3ivan (172.16.90.163) |
| Crear el usuario `ivan` | Tarea «Crear el usuario ivan» (módulo `user`, con home y bash) |
| Desinstalar apache2 | Tarea «Desinstalar apache2» (módulo `apt`, `state: absent` y `purge`). WEB3ivan lo trae de la parte 2 |
| Instalar nginx y comprobar que el servicio funciona | Tareas «Instalar nginx», «Arrancar nginx y habilitarlo al inicio» y «Comprobar que nginx responde en el puerto 80». Esta última usa el módulo `uri`: si nginx no contesta con HTTP 200, el playbook falla |
| Crear `/var/www/html/app` con permisos 755 | Tarea «Crear /var/www/html/app con permisos 755» (módulo `file`, `mode: "0755"`) |
| Copiar `ejemplo.html` local, con nombre y apellidos | [`ejemplo.html`](ejemplo.html), con «Ivan Gastineau Laine», y la tarea «Copiar ejemplo.html» (módulo `copy`) |

La última tarea comprueba además que nginx sirve `/app/ejemplo.html` y que la página lleva el nombre del autor.

## 2. Requisitos

- **La [parte 2](../2-terraform/README.md) levantada:** el Proxmox encendido, y WEB2ivan y WEB3ivan creadas y en marcha. El Proxmox está en pcciberA-09, así que esta parte, como la 2, solo se puede probar en clase.
- **La clave SSH de la parte 2:** `~/.ssh/id_rsa`, la privada que corresponde a la `~/.ssh/id_rsa.pub` que Terraform metió en el usuario `ubuntu` de las VMs. El inventario la indica con `ansible_ssh_private_key_file`.
- **Llegar desde el PC a la red del Proxmox** (172.16.90.0/24, la vmnet8 de VMware). Si `ping 172.16.90.162` no contesta, falta el `sudo chmod a+rw /dev/vmnet8` que explica la parte 2.
- **Ansible en Linux:** ansible-core 2.16 o posterior. Probado con la 2.17.14. Las VMs son Ubuntu 22.04, con Python 3.10.

## 3. Levantar

Todos los comandos se lanzan **dentro de la carpeta `3-ansible`**, que es donde están `hosts`, `playbook.yml` y `ejemplo.html`.

Un comando:

```bash
cd 3-ansible
ansible-playbook -i hosts playbook.yml         # aplica las tareas en WEB2ivan y WEB3ivan
```

- Se puede lanzar justo después de crear las VMs en la parte 2: antes de las tareas, el playbook espera a que cloud-init termine y a que Ubuntu acabe sus actualizaciones automáticas del primer arranque, que ocupan apt (`pre_tasks`, desde el 04/12/2026).
- Para ver antes que Ansible llega a las dos VMs: `ansible -i hosts web -m ping` (las dos contestan `"ping": "pong"`).
- Lanzado otra vez, sale `changed=0` en las dos: es idempotente.
- Si en el PC está instalado `cowsay`, Ansible dibuja una vaca en cada tarea. Para una salida limpia: `ANSIBLE_NOCOWS=1 ansible-playbook -i hosts playbook.yml`.
- Si apache2 se ha comprobado ya en la parte 2, no hace falta preparar nada: WEB3ivan lo trae instalado y la tarea de desinstalarlo sale `changed`.

## 4. Comprobar

**Salida del playbook (clase, 27/11/2026; el resumen, con las tres esperas del principio que se añadieron el 04/12, en casa el 07/12/2026).** Primera ejecución:

```text
TASK [Desinstalar apache2]
ok: [WEB2ivan]
changed: [WEB3ivan]

TASK [Instalar nginx]
ok: [WEB2ivan]
changed: [WEB3ivan]

TASK [Mostrar el resultado de la comprobación]
ok: [WEB2ivan] => { "msg": "nginx responde con HTTP 200 en WEB2ivan" }
ok: [WEB3ivan] => { "msg": "nginx responde con HTTP 200 en WEB3ivan" }

PLAY RECAP
WEB2ivan : ok=13  changed=3  unreachable=0  failed=0  skipped=0
WEB3ivan : ok=13  changed=5  unreachable=0  failed=0  skipped=0
```

- Las tres primeras tareas (`pre_tasks`) esperan a que Ubuntu termine su primer arranque (cloud-init y las actualizaciones automáticas). No cambian nada: siempre salen `ok`.
- **WEB2ivan** ya tenía nginx (de la parte 2) y no tenía apache2. Cambian el usuario, el directorio y la página.
- **WEB3ivan** tenía apache2 (de la parte 2). Además, se desinstala apache2 y se instala nginx.
- «Arrancar nginx» sale `ok` en las dos, porque apt ya arranca nginx al instalarlo.
- En la segunda ejecución, `changed=0` en las dos.

**En el navegador:** http://172.16.90.162/app/ejemplo.html y http://172.16.90.163/app/ejemplo.html muestran «Ivan Gastineau Laine». Desde la terminal:

```bash
curl -s http://172.16.90.162/app/ejemplo.html | grep h1
curl -s http://172.16.90.163/app/ejemplo.html | grep h1
```

**Dentro de las VMs, con el propio Ansible:**

```bash
ansible -i hosts web -b -m shell -a "id ivan; stat -c '%a %n' /var/www/html/app; systemctl is-active nginx; dpkg -l apache2 2>/dev/null | grep -c '^ii'"
```

En las dos salió `uid=1001(ivan)…`, `755 /var/www/html/app`, `active` y `0` (apache2 no está instalado).

**Capturas** (el enunciado las marca como «NO ES NECESARIO»): la ejecución del playbook (el `PLAY RECAP` con `failed=0`) y el navegador con una de las dos direcciones.

## 5. Parar y limpiar

El playbook no deja nada encendido en el PC: lo que cambia está dentro de las VMs. Se paran con el Proxmox, como explica la [parte 2](../2-terraform/README.md#5-parar-y-limpiar): en su web, nodo `pve` → *Shutdown*.

Para volver al estado de antes de la parte 3, se recrean las dos VMs desde `2-terraform`:

```bash
terraform apply -replace='proxmox_virtual_environment_vm.vm["WEB2ivan"]' -replace='proxmox_virtual_environment_vm.vm["WEB3ivan"]'
```

## 6. Decisiones

- **WEB2ivan y WEB3ivan, las VMs de Terraform,** porque así lo pide el enunciado. Una versión anterior del enunciado dejaba elegir, y esta parte se hizo primero con las VMs de Vagrant (WEB0 y WEB1); se cambió el 27/11/2026.
- **El usuario `ubuntu` y la clave `~/.ssh/id_rsa`:** son el usuario y la clave que la parte 2 configura con cloud-init. No hace falta copiar ni preparar claves.
- **Todo en el inventario y nada en `ansible.cfg`:** en casa la carpeta está en un disco de Windows (`/mnt/d`, en WSL) y tiene permisos de escritura para todos, y Ansible ignora un `ansible.cfg` en una carpeta así. Con todo en `hosts`, funciona igual en los dos sitios.
- **`StrictHostKeyChecking=no` y `UserKnownHostsFile=/dev/null`:** si las VMs se recrean con Terraform, cambia su clave de host, y ssh se negaría a conectar por no coincidir con la guardada. Son VMs de prácticas, no máquinas de producción.
- **apache2 se desinstala antes de instalar nginx:** apache2 ocupa el puerto 80 en WEB3ivan, y nginx no podría arrancar. En la primera ejecución se ve en acción: las dos tareas salen `changed` en WEB3ivan.
- **La comprobación con `uri`** y no solo con `service`: que el servicio esté «arrancado» no garantiza que conteste. Una petición HTTP real sí lo demuestra, y si falla, el playbook acaba en error.
- **`cache_valid_time: 3600`:** el `apt-get update` solo se repite si la caché tiene más de una hora. Así la segunda ejecución no cuenta como cambio y queda `changed=0`.

[Volver al índice](../README.md)
