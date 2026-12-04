# Parte 2 — Terraform: tres máquinas virtuales en Proxmox (1 punto)

**Estado:** hecha y comprobada en clase (pcciberA-09), con el Proxmox de la VM de VMware.

Los archivos de esta carpeta crean en Proxmox tres VMs Ubuntu 22.04 clonadas de una plantilla con cloud-init. Cada una lleva su nombre, su hostname y sus paquetes.

| Archivo | Qué hace |
| --- | --- |
| [`main.tf`](main.tf) | El provider `bpg/proxmox` (versión fijada) y las tres VMs, con `for_each` sobre la tabla `local.vms` |
| [`variables.tf`](variables.tf) | Lo que cambia de un Proxmox a otro: URL de la API, nodo, plantilla, puerta de enlace y claves SSH. El token, como `sensitive` |
| [`outputs.tf`](outputs.tf) | Al terminar, enseña el ID, el hostname y la IP de cada VM |
| [`terraform.tfvars.example`](terraform.tfvars.example) | Modelo del archivo con el token: se copia a `terraform.tfvars`, que no se sube |
| [`.terraform.lock.hcl`](.terraform.lock.hcl) | Fija la versión exacta y la firma del provider descargado |

## Índice

1. [Qué cumple](#1-qué-cumple)
2. [Requisitos](#2-requisitos)
3. [Levantar](#3-levantar)
4. [Comprobar](#4-comprobar)
5. [Parar y limpiar](#5-parar-y-limpiar)
6. [Decisiones](#6-decisiones)

## 1. Qué cumple

| Requisito | BBDDivan | WEB2ivan | WEB3ivan | Dónde |
| --- | --- | --- | --- | --- |
| Nombre de la máquina | BBDDivan | WEB2ivan | WEB3ivan | Clave de `local.vms`, que pasa a `name` |
| Nombre del host | servidorBBDDivan | servidorWebivan | servidorWeb2ivan | `hostname` de `local.vms`, aplicado con `hostnamectl` en el `remote-exec` |
| Al crearse | Instala `python-pip` | Instala `nginx` | Actualiza todos los paquetes e instala `apache2` | `packages` y `upgrade` de `local.vms`, que ejecuta el `remote-exec` |

Además, cada VM tiene su ID (201, 202 y 203), su IP fija (172.16.90.161, .162 y .163) y las etiquetas `ivan` y `parte2`.

## 2. Requisitos

- **Terraform 1.5 o posterior.** Probado con Terraform 1.15.5 en clase. El provider `bpg/proxmox` 0.116.0 lo descarga `terraform init`.
- **Un Proxmox con:**
  - la API en `https://172.16.90.200:8006/` y el nodo `pve`;
  - la plantilla 500, Ubuntu 22.04 con cloud-init;
  - el puente `vmbr0` en la red 172.16.90.0/24, con puerta de enlace en 172.16.90.2;
  - las IPs .161 a .163 y los IDs 201 a 203 libres.

  Si algo cambia, se ajusta en `terraform.tfvars` sin tocar el código: ver [`variables.tf`](variables.tf).
- **Un token de la API de Proxmox** (`usuario@realm!id=secreto`) con permiso para clonar y crear VMs. No está en el repositorio.
- **Una clave SSH** en `~/.ssh/id_rsa` y `~/.ssh/id_rsa.pub`. Si no hay, se crea con `ssh-keygen -t rsa -b 4096 -N "" -f ~/.ssh/id_rsa`. Cloud-init mete la pública en el usuario `ubuntu`, y Terraform entra con la privada para el `remote-exec`.
- **En clase, el Proxmox es una VM de VMware Workstation** en la red NAT `vmnet8`. Para que las VMs de dentro del Proxmox tengan red, VMware tiene que dejar poner la tarjeta en modo promiscuo. En Linux eso pide permisos sobre `/dev/vmnet8`, y VMware los vuelve a dejar en solo root cada vez que arranca el PC. Ver el paso 1 de [Levantar](#3-levantar).

## 3. Levantar

Solo en clase (el Proxmox está en el PC del aula). Todos los comandos de Terraform se lanzan **dentro de la carpeta `2-terraform`**.

1. **Permitir el modo promiscuo en la red de VMware.** Se hace una vez cada vez que se enciende el PC, y **antes** de encender el Proxmox:

   ```bash
   sudo chmod a+rw /dev/vmnet8
   ```

   Sin esto, las VMs arrancan, pero no responden ni a ping ni a SSH, y `terraform apply` falla tras 10 minutos con `dial tcp 172.16.90.16x:22: i/o timeout`. El log de la VM de VMware (`vmware.log`) lo dice: *«attempted to enable promiscuous mode… This is not allowed»*. Si el Proxmox ya estaba encendido, después del `chmod` hay que reconectar su tarjeta (en VMware: *VM → Removable Devices → Network Adapter → Disconnect* y luego *Connect*) o reiniciarlo.

2. **Encender el Proxmox** (la VM de VMware) y esperar a que conteste https://172.16.90.200:8006. Tarda unos minutos.

3. **El token, una sola vez por PC:**

   ```bash
   cd 2-terraform
   cp terraform.tfvars.example terraform.tfvars
   chmod 600 terraform.tfvars
   nano terraform.tfvars        # poner el token real
   ```

4. **Crear las VMs, con un comando:**

   ```bash
   terraform init               # solo la primera vez en cada carpeta: descarga el provider (la versión del .terraform.lock.hcl)
   terraform apply              # enseña el plan ("Plan: 3 to add, 0 to change, 0 to destroy.") y, con "yes", crea las tres VMs
   ```

   - Unos 3-4 minutos. Al terminar sale `Apply complete! Resources: 3 added` y la tabla `maquinas`, con el ID, el hostname y la IP de cada una (se puede volver a ver con `terraform output`).
   - `terraform plan` enseña lo mismo sin crear nada; con las VMs ya creadas, dice `No changes`.
   - Antes de instalar, el `remote-exec` espera a que cloud-init termine y a que Ubuntu acabe sus actualizaciones automáticas del primer arranque (`apt-daily` y `apt-daily-upgrade`), que ocupan apt. Sin eso, `apt-get` podía fallar con `Could not get lock` (le pasó a la parte 7 el 04/12/2026).

Las VMs tienen `onboot=1`: si se apaga y se enciende el Proxmox, arrancan solas y no hay que repetir el `apply`.

## 4. Comprobar

**En la web de Proxmox** (https://172.16.90.200:8006, nodo `pve`): BBDDivan (201), WEB2ivan (202) y WEB3ivan (203) en marcha, con las etiquetas `ivan` y `parte2`.

**Dentro de cada VM:**

```bash
ssh ubuntu@172.16.90.161 "hostname; cloud-init status; dpkg -l python-pip | grep ^ii; pip2 --version"
ssh ubuntu@172.16.90.162 "hostname; cloud-init status; systemctl is-active nginx"
ssh ubuntu@172.16.90.163 "hostname; cloud-init status; systemctl is-active apache2; apt list --upgradable 2>/dev/null | grep -c upgradable"
curl -s http://172.16.90.162/ | grep -o "<title>.*</title>"
curl -s http://172.16.90.163/ | grep -o "<title>.*</title>"
```

Esto es lo que salió en clase (28/10/2026):

| Comprobación | BBDDivan | WEB2ivan | WEB3ivan |
| --- | --- | --- | --- |
| `hostname` | servidorBBDDivan | servidorWebivan | servidorWeb2ivan |
| `hostname` después de reiniciar la VM | servidorBBDDivan | servidorWebivan | servidorWeb2ivan |
| `cloud-init status` | `status: done` | `status: done` | `status: done` |
| Paquete | `python-pip 20.3.4+dfsg-4` (comando `pip2`) | nginx `active`, HTTP 200 | apache2 `active`, HTTP 200 |
| Paquetes pendientes | 0 | 0 | 0 |

- Los dos `curl` devuelven `<title>Welcome to nginx!</title>` y `<title>Apache2 Ubuntu Default Page: It works</title>`.
- La primera vez, `ssh` pregunta si aceptas la clave de host: se responde `yes`. Si las VMs se vuelven a crear, la clave cambia y `ssh` se niega a conectar (`REMOTE HOST IDENTIFICATION HAS CHANGED`). Se arregla borrando la antigua: `ssh-keygen -R 172.16.90.161` (y lo mismo con .162 y .163).
- `python-pip` es el pip de Python 2.7. Su comando es `pip2`, porque en Ubuntu 22.04 `pip` a secas está reservado para el de Python 3 (`python3-pip`).
- `terraform plan` después del `apply` dice `No changes. Your infrastructure matches the configuration.`
- **Antes de la parte 3.** El playbook de la [parte 3](../3-ansible/README.md) trabaja sobre WEB2ivan y WEB3ivan, y en WEB3ivan cambia apache2 por nginx. Por eso, apache2 se comprueba antes de lanzar la parte 3. Para volver a dejar WEB3ivan como la crea esta parte, se recrea solo esa VM: `terraform apply -replace='proxmox_virtual_environment_vm.vm["WEB3ivan"]'`.

**Capturas:** la web de Proxmox con las tres VMs, y la salida del `terraform apply` o de `terraform output`.

## 5. Parar y limpiar

```bash
terraform destroy            # borra las tres VMs (pide escribir "yes")
```

Para dejarlas como están, basta con apagar el Proxmox desde el propio Proxmox: en la web, nodo `pve` → botón *Shutdown*. Apaga primero sus VMs y después el nodo, y la VM de VMware se queda apagada. Al volver a encenderlo, las VMs arrancan solas.

El apagado ordenado de VMware (*Shut Down Guest* o `vmrun stop … soft`) no sirve: necesita VMware Tools dentro de la VM, y el Proxmox no las tiene (`Error: The VMware Tools are not running`). No conviene apagarlo de golpe (*Power Off*), porque es como quitarle la corriente y se pueden estropear los discos.

El estado (`terraform.tfstate`) solo existe en el PC donde se lanzó el `apply`: no se sube al repositorio. En otro PC u otro Proxmox, las VMs se crean de cero con `terraform init` y `terraform apply`.

## 6. Decisiones

- **Proxmox**, y no AWS: es lo que indicó el profesor, y es el Proxmox del PC de la revisión.
- **`python-pip`, como pide el enunciado.** Existe en la plantilla (Ubuntu 22.04, repositorio universe), aunque no en Ubuntu 20.04. No se puede instalar a la vez que `python3-pip`, que declara `Breaks: python-pip`; por eso solo va `python-pip`.
- **`remote-exec` para el hostname y los paquetes**, y cloud-init de Proxmox solo para la red, el DNS y la clave SSH. Con user-data propio de cloud-init no haría falta SSH, pero el provider sube esos archivos (*snippets*) al nodo por SSH como root, y eso exige otra credencial. `remote-exec` necesita el bloque `connection` con la IP y la clave, como avisa el enunciado.
- **El hostname es distinto del nombre de la VM.** Proxmox le pasa a cloud-init el nombre de la VM como hostname. El `remote-exec` lo cambia con `hostnamectl`, deja `preserve_hostname: true` en `/etc/cloud/cloud.cfg.d/` para que cloud-init no lo vuelva a cambiar en cada arranque, y añade el hostname a `/etc/hosts` y a su plantilla, para que `sudo` lo resuelva. Comprobado reiniciando las tres VMs.
- **La actualización del primer arranque.** Proxmox pide a cloud-init que actualice los paquetes en el primer arranque de cada VM (`package_upgrade: true`), y solo `root@pam` puede desactivarlo, no un token de otro usuario. Así que las tres VMs salen actualizadas. WEB3ivan hace además su propio `apt-get full-upgrade`, que es el requisito del enunciado, y no depende de esa opción de Proxmox. El `remote-exec` espera a que cloud-init termine (`cloud-init status --wait`) y apt espera al bloqueo (`DPkg::Lock::Timeout=300`), para no chocar con esa actualización.
- **Agente QEMU desactivado** (`agent { enabled = false }`): la imagen no trae `qemu-guest-agent`, y con el agente activado el provider esperaría su respuesta hasta agotar el tiempo.
- **IDs 201 a 203 e IPs .161 a .163:** en ese Proxmox ya hay otras VMs (101 a 103, IPs .151 a .153) de un ejercicio anterior, que se dejan intactas. Cada carpeta de Terraform tiene su propio estado, así que esta no las toca.
- **Token fuera del repositorio:** va en `terraform.tfvars`, que está en el `.gitignore` (junto con `*.tfstate`, `tfplan` y `.terraform/`). El repositorio solo lleva el modelo `terraform.tfvars.example`. La variable es `sensitive`, así que Terraform no la muestra en pantalla.
- **Versión del provider fijada** (`0.116.0`) y `.terraform.lock.hcl` en el repositorio: cualquier PC descarga exactamente el mismo provider.
- **`clone.retries = 3`:** las tres VMs se clonan a la vez de la misma plantilla, y si Proxmox la tiene bloqueada un momento, se reintenta en lugar de fallar.

[Volver al índice](../README.md)
