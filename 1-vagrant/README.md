# Parte 1 — Vagrant: tres máquinas virtuales (1 punto)

**Estado:** hecha y comprobada en clase (pcciberA-09).

Un único [`Vagrantfile`](Vagrantfile) crea tres máquinas virtuales `ubuntu/focal64` en VirtualBox, cada una con su nombre, hostname, memoria, CPUs, IP privada, redirección de puerto y provisionamiento.

## Índice

1. [Qué cumple](#1-qué-cumple)
2. [Requisitos](#2-requisitos)
3. [Levantar](#3-levantar)
4. [Comprobar](#4-comprobar)
5. [Parar y limpiar](#5-parar-y-limpiar)
6. [Decisiones](#6-decisiones)

## 1. Qué cumple

La redirección de puertos va del puerto de la VM (guest) al del host. Cada requisito es una línea concreta del `Vagrantfile`:

| Requisito | BBDDivan | WEB0ivan | WEB1ivan | Dónde |
| --- | --- | --- | --- | --- |
| Box | `ubuntu/focal64` | `ubuntu/focal64` | `ubuntu/focal64` | `config.vm.box` (común) |
| Nombre de la máquina | BBDDivan | WEB0ivan | WEB1ivan | `config.vm.define` y `vb.name` |
| Nombre del host | servidorBBDDivan | servidorWebivan | servidorWeb2ivan | `vm.hostname` |
| Memoria | 2048 MB | 1024 MB | 2048 MB | `vb.memory` |
| CPUs | 2 | 2 | 2 | `vb.cpus` |
| Redirección de puerto | 3306 → 33060 | 80 → 8080 | 80 → 9090 | `forwarded_port` |
| IP en la red privada | 192.168.56.31 | 192.168.56.32 | 192.168.56.33 | `private_network` |
| Al crearse | Instala `python3-pip` | Instala `default-jre` | Actualiza todos los paquetes | `vm.provision "shell"` |

El enunciado pide `python3-pip` para la primera máquina: es el nombre correcto del paquete en Ubuntu 20.04.

## 2. Requisitos

| Herramienta | Casa (Windows 11 + WSL) | Clase (Linux MAX, pcciberA-09) |
| --- | --- | --- |
| Vagrant | 2.4.9, en Windows | 2.4.9 |
| VirtualBox | 7.2.14, en Windows | 7.1.18 |

- 5 GB de RAM libres (2048 + 1024 + 2048 MB) y unos 7 GB de disco (en clase ocupan 2,3, 2,5 y 2,1 GB).
- Conexión a Internet la primera vez: se descarga la box (unos 0,5 GB) y los paquetes de apt.
- Los puertos 33060, 8080 y 9090 del host, libres.

## 3. Levantar

Todos los comandos se lanzan **dentro de la carpeta `1-vagrant`**, donde está el `Vagrantfile`.

**En clase (Linux MAX):**

```bash
cd 1-vagrant
vagrant box add ubuntu/focal64 --box-version 20240821.0.1 --provider virtualbox   # solo la primera vez en cada PC
vagrant validate      # comprueba la sintaxis: "Vagrantfile validated successfully."
vagrant up            # crea y provisiona las tres VMs (unos 4 minutos en clase con la box ya descargada)
```

**En casa (WSL):** Vagrant y VirtualBox están en Windows, así que se llaman a través de PowerShell, desde la misma carpeta:

```bash
cd 1-vagrant
powershell.exe -Command "vagrant up"
```

- Antes de instalar nada, cada VM espera a que Ubuntu termine las actualizaciones automáticas de su primer arranque (`apt-daily` y `apt-daily-upgrade`), que ocupan apt. Lo hace el bloque `esperar-apt` del `Vagrantfile` (desde el 04/12/2026), que Vagrant lanza antes que el de cada máquina. Sin él, el `apt-get` de una VM podía fallar con `Could not get lock`.
- Si el provisionamiento de una máquina falla a medias (por ejemplo, por un corte de red), se repite solo el de esa máquina con `vagrant provision WEB1ivan`.
- **En casa, con WSL 2 activo,** VirtualBox no puede usar la virtualización del procesador (la tiene Hyper-V) y funciona por encima de Hyper-V. El 04/12/2026, con VirtualBox 7.2.14, la primera VM se quedó colgada a los 4 segundos de arrancar, y `vagrant up` terminó por `boot_timeout`. Esta parte se prueba en clase, donde VirtualBox va directo sobre el procesador.

## 4. Comprobar

```bash
vagrant status
VBoxManage list runningvms
vagrant port BBDDivan
vagrant port WEB0ivan
vagrant port WEB1ivan
vagrant ssh BBDDivan -c "hostname; nproc; free -m | head -2; ip -4 -br addr show enp0s8; pip3 --version"
vagrant ssh WEB0ivan -c "hostname; nproc; free -m | head -2; ip -4 -br addr show enp0s8; java -version"
vagrant ssh WEB1ivan -c "hostname; nproc; free -m | head -2; ip -4 -br addr show enp0s8; apt list --upgradable 2>/dev/null | grep -c upgradable"
```

En casa, cada comando va dentro de `powershell.exe -Command "..."`.

Esto es lo que salió en clase (pcciberA-09, 28/10/2026):

| Comprobación | BBDDivan | WEB0ivan | WEB1ivan |
| --- | --- | --- | --- |
| `vagrant status` | `running (virtualbox)` | `running (virtualbox)` | `running (virtualbox)` |
| `VBoxManage list runningvms` | `"BBDDivan"` | `"WEB0ivan"` | `"WEB1ivan"` |
| `vagrant port` | `3306 (guest) => 33060 (host)` | `80 (guest) => 8080 (host)` | `80 (guest) => 9090 (host)` |
| `hostname` | servidorBBDDivan | servidorWebivan | servidorWeb2ivan |
| `nproc` | 2 | 2 | 2 |
| `free -m` (total) | 1971 | 964 | 1971 |
| `ip -4 -br addr show enp0s8` | 192.168.56.31/24 | 192.168.56.32/24 | 192.168.56.33/24 |
| Paquete | `pip 20.0.2 … (python 3.8)` | `openjdk version "11.0.27"` | `0` paquetes pendientes |

- `free -m` da algo menos de 2048 o 1024 MB porque el kernel se reserva una parte. La memoria asignada exacta se ve con `VBoxManage showvminfo BBDDivan --machinereadable | grep -E '^(memory|cpus)='`: `memory=2048` y `cpus=2`.
- `vagrant port` también enseña el puerto de SSH de cada VM: 2222, 2200 y 2201. Vagrant los elige solo para que no choquen (en el log sale `Fixed port collision for 22 => 2222`).

Avisos que salen y se pueden ignorar:

- `The guest additions on this VM do not match the installed version of VirtualBox`: la box trae las Guest Additions 6.1.50 y VirtualBox es 7.x. La carpeta compartida `/vagrant` se monta igual.
- `bash: warning: setlocale: LC_ALL: cannot change locale (es_ES.UTF-8)` en `vagrant ssh`: SSH pasa a la VM el idioma del PC, que en la VM no está instalado. No afecta a nada.
- Las líneas de apt en rojo durante `vagrant up`: Vagrant pinta en rojo todo lo que va a stderr. Lo que cuenta es que `vagrant up` termine sin error.

Los puertos 8080 y 9090 no responden: en las VMs web no hay ningún servidor en el puerto 80, porque el enunciado no pide instalarlo. Las redirecciones quedan preparadas para cuando lo haya.

**Captura:** el VirtualBox Manager con las tres VMs en ejecución y la salida de `vagrant status`.

## 5. Parar y limpiar

```bash
vagrant halt          # apaga las tres VMs; se conservan y vagrant up las vuelve a encender
vagrant up            # las enciende otra vez, sin repetir el provisionamiento
vagrant destroy -f    # las borra por completo (disco incluido)
```

Antes de levantar otra parte que use mucha memoria, apágalas con `vagrant halt`.

## 6. Decisiones

- **Versión de la box fijada** (`box_version = "20240821.0.1"`): es la última de `ubuntu/focal64`. Así en casa y en clase se usa exactamente la misma imagen.
- **`vb.name`** además de `config.vm.define`: el primero es el nombre que se ve en VirtualBox, y el segundo el que usa Vagrant en sus comandos. Los dos son el del enunciado.
- **`boot_timeout = 600`**: en casa VirtualBox comparte el hipervisor con WSL 2 (Hyper-V) y el arranque puede pasar de los 300 segundos que espera Vagrant por defecto.
- **`DEBIAN_FRONTEND=noninteractive`** y, en WEB1, `--force-confdef --force-confold`: la actualización no se queda parada preguntando qué hacer con los archivos de configuración modificados.
- **`full-upgrade`** en WEB1, en lugar de `upgrade`: actualiza también los paquetes que necesitan instalar o quitar dependencias (por ejemplo, un kernel nuevo), así que de verdad no queda nada pendiente.
- **Estado local fuera del repositorio:** `.vagrant/` (con las claves SSH privadas de cada VM) y el registro `*-cloudimg-console.log` están en el `.gitignore`.

[Volver al índice](../README.md)
