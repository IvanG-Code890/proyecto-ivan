# Parte 3 — Ansible: playbook sobre WEB0 y WEB1 (1 punto)

**Estado:** hecha y comprobada en clase (pcciberA-09).

Un playbook ([`playbook.yml`](playbook.yml)) con su inventario ([`hosts`](hosts)) configura WEB0ivan y WEB1ivan, las VMs de Vagrant de la [parte 1](../1-vagrant/README.md): crea el usuario `ivan`, cambia apache2 por nginx y publica [`ejemplo.html`](ejemplo.html).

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
| Playbook junto con el archivo `hosts` | [`playbook.yml`](playbook.yml) y [`hosts`](hosts), grupo `[web]` con WEB0ivan (192.168.56.32) y WEB1ivan (192.168.56.33) |
| Crear el usuario `ivan` | Tarea «Crear el usuario ivan» (módulo `user`, con home y bash) |
| Desinstalar apache2 | Tarea «Desinstalar apache2» (módulo `apt`, `state: absent` y `purge`) |
| Instalar nginx y comprobar que el servicio funciona | Tareas «Instalar nginx», «Arrancar nginx y habilitarlo al inicio» y «Comprobar que nginx responde en el puerto 80» (módulo `uri`: si nginx no contesta con HTTP 200, el playbook falla) |
| Crear `/var/www/html/app` con permisos 755 | Tarea «Crear /var/www/html/app con permisos 755» (módulo `file`, `mode: "0755"`) |
| Copiar `ejemplo.html` local, con nombre y apellidos | [`ejemplo.html`](ejemplo.html), con «Ivan Gastineau Laine», y la tarea «Copiar ejemplo.html» (módulo `copy`) |

La última tarea comprueba además que nginx sirve `/app/ejemplo.html` y que la página lleva el nombre del autor.

## 2. Requisitos

- La [parte 1](../1-vagrant/README.md) levantada: WEB0ivan y WEB1ivan en marcha (`vagrant status` en `1-vagrant`).
- Ansible en Linux (en casa, dentro de WSL): ansible-core de la 2.16 a la 2.19. Probado en clase con la 2.17.14; en casa, Ubuntu 24.04 trae la 2.16.3. La 2.20 y posteriores ya no gestionan el Python 3.8 de las VMs `focal`; en ese caso, una versión anterior en un entorno virtual:

  ```bash
  python3 -m venv ~/venv-ansible
  ~/venv-ansible/bin/pip install "ansible-core>=2.16,<2.20"
  source ~/venv-ansible/bin/activate
  ```

- Llegar desde el PC a la red privada 192.168.56.0/24 (la red host-only de VirtualBox).

## 3. Levantar

Todos los comandos se lanzan **dentro de la carpeta `3-ansible`**, que es donde están `hosts`, `playbook.yml` y `ejemplo.html`.

```bash
cd 3-ansible
bash preparar-claves.sh                        # copia las claves de Vagrant a ~/.ssh/vagrant con permisos 600
ansible -i hosts web -m ping                   # las dos VMs tienen que contestar "pong"
ansible-playbook -i hosts playbook.yml         # aplica las tareas
ansible-playbook -i hosts playbook.yml         # segunda vez: changed=0 en las dos, es idempotente
```

- `preparar-claves.sh` se vuelve a lanzar cada vez que las VMs de la parte 1 se recreen (`vagrant destroy` y `vagrant up`), porque las claves cambian.
- Es igual en casa (WSL) y en clase. En casa el script es imprescindible: desde `/mnt/c` las claves aparecen con permisos 777 y ssh las rechaza.
- Si en el PC está instalado `cowsay`, Ansible dibuja una vaca en cada tarea. Para una salida limpia: `ANSIBLE_NOCOWS=1 ansible-playbook -i hosts playbook.yml`.

**Opcional, para ver la desinstalación de apache2 en acción:** las VMs de Vagrant no traen apache2, así que esa tarea sale `ok` (no había nada que quitar). Para que salga `changed`, se instala antes a mano en las dos VMs:

```bash
ansible -i hosts web -b -m apt -a "name=apache2 state=present update_cache=true"
```

## 4. Comprobar

**Salida del playbook (clase, 28/10/2026).** Primera ejecución, con apache2 instalado antes:

```text
TASK [Mostrar el resultado de la comprobación]
ok: [WEB0ivan] => { "msg": "nginx responde con HTTP 200 en WEB0ivan" }
ok: [WEB1ivan] => { "msg": "nginx responde con HTTP 200 en WEB1ivan" }

PLAY RECAP
WEB0ivan : ok=10  changed=5  unreachable=0  failed=0  skipped=0
WEB1ivan : ok=10  changed=5  unreachable=0  failed=0  skipped=0
```

Cambian el usuario, apache2, nginx, el directorio y la página. «Arrancar nginx» sale `ok` porque apt ya arranca nginx al instalarlo. En la segunda ejecución, `changed=0` en las dos.

**En el navegador:**

| Máquina | Por el puerto redirigido | Por la IP privada |
| --- | --- | --- |
| WEB0ivan | http://localhost:8080/app/ejemplo.html | http://192.168.56.32/app/ejemplo.html |
| WEB1ivan | http://localhost:9090/app/ejemplo.html | http://192.168.56.33/app/ejemplo.html |

Las cuatro direcciones muestran «Ivan Gastineau Laine». Desde la terminal:

```bash
curl -s http://localhost:8080/app/ejemplo.html | grep h1
curl -s http://localhost:9090/app/ejemplo.html | grep h1
```

**Dentro de las VMs, con el propio Ansible:**

```bash
ansible -i hosts web -b -m shell -a "id ivan; stat -c '%a %n' /var/www/html/app; systemctl is-active nginx; dpkg -l apache2 | grep -c '^ii'"
```

En las dos: `uid=1002(ivan)…`, `755 /var/www/html/app`, `active` y `0` (apache2 no está instalado).

**Capturas:** la ejecución del playbook (el `PLAY RECAP` con `failed=0`) y el navegador con http://localhost:8080/app/ejemplo.html o http://localhost:9090/app/ejemplo.html.

## 5. Parar y limpiar

El playbook no deja nada encendido en el PC: lo que cambia está dentro de las VMs. Se paran desde la parte 1:

```bash
cd ../1-vagrant
vagrant halt          # apaga las VMs; nginx y la página se conservan
```

Para volver al estado de antes de la parte 3, se recrean las VMs (`vagrant destroy -f` y `vagrant up` en `1-vagrant`). Las claves copiadas se borran con `rm ~/.ssh/vagrant/web0ivan ~/.ssh/vagrant/web1ivan`.

## 6. Decisiones

- **Las VMs de Vagrant (WEB0 y WEB1)** y no las de Terraform: el enunciado deja elegir, y estas son locales y están siempre disponibles en el PC de la revisión.
- **Todo en el inventario y nada en `ansible.cfg`:** en casa la carpeta está en `/mnt/c` y tiene permisos de escritura para todos, y Ansible ignora un `ansible.cfg` en una carpeta así. Con todo en `hosts`, funciona igual en los dos sitios.
- **`preparar-claves.sh`:** el inventario apunta a `~/.ssh/vagrant/…` y no a `../1-vagrant/.vagrant/…`, para que ssh reciba siempre una clave con permisos 600. Las claves no se suben al repositorio: `.vagrant/` está en el `.gitignore` y la copia queda en la home de cada PC.
- **`StrictHostKeyChecking=no` y `UserKnownHostsFile=/dev/null`:** al recrear las VMs cambia su clave de host, y ssh se negaría a conectar por no coincidir con la guardada. Son VMs locales de prácticas, no máquinas de producción.
- **apache2 se desinstala antes de instalar nginx:** si apache2 estuviera ocupando el puerto 80, nginx no podría arrancar. Comprobado instalándolo antes a propósito.
- **La comprobación con `uri`** y no solo con `service`: que el servicio esté «arrancado» no garantiza que conteste. Una petición HTTP real sí lo demuestra, y si falla, el playbook acaba en error.
- **`cache_valid_time: 3600`:** el `apt-get update` solo se repite si la caché tiene más de una hora. Así la segunda ejecución no cuenta como cambio y queda `changed=0`.

[Volver al índice](../README.md)
