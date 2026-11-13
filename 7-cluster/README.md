# Parte 7 — Cluster Kubernetes automatizado de tres VMs (2 puntos)

**Estado:** hecha y comprobada en clase (pcciberA-09, 13/11/2026).

Un solo `vagrant up` crea tres máquinas virtuales `ubuntu/jammy64` y monta en ellas un cluster de Kubernetes con **kubeadm**: un master (plano de control) y dos workers. Al terminar, el cluster está listo y existe el usuario `ivan`, sin ningún paso a mano:

- **en Linux**, en los tres nodos;
- **en Kubernetes**, con su propio certificado y sus permisos (RBAC). El usuario Linux `ivan` usa `kubectl` como el usuario de Kubernetes `ivan`, no como administrador.

| VM | IP | RAM | CPUs | Papel |
| --- | --- | --- | --- | --- |
| `k8s-master-ivan` | 192.168.56.41 | 3072 MB | 2 | Plano de control: API server, etcd, scheduler, controller-manager y CoreDNS |
| `k8s-worker1-ivan` | 192.168.56.42 | 2048 MB | 2 | Worker: ejecuta los pods de las aplicaciones |
| `k8s-worker2-ivan` | 192.168.56.43 | 2048 MB | 2 | Worker: ejecuta los pods de las aplicaciones |

```text
                vagrant up  (en orden: master, worker1, worker2)
                     │
   ┌─────────────────┼──────────────────────────────────────────────────┐
   │ los tres nodos: usuario.sh (usuario Linux ivan)                    │
   │                 comun.sh   (sin swap, containerd, kubeadm/kubelet) │
   └─────────────────┼──────────────────────────────────────────────────┘
                     │
   master.sh ── kubeadm init ── Flannel ── rbac-ivan.yaml ── certificado de ivan (CSR)
                     │
                     └──> generado/join.sh y generado/kubeconfig-ivan.yaml   (carpeta compartida /vagrant)
                                    │
   worker.sh (worker1 y worker2) ───┴── kubeadm join ── kubectl de ivan
```

```text
7-cluster/
├── Vagrantfile          las tres VMs, las versiones fijadas y el orden de los scripts
├── rbac-ivan.yaml       namespace ivan y permisos del usuario de Kubernetes ivan
├── scripts/
│   ├── usuario.sh       usuario Linux ivan (los tres nodos)
│   ├── comun.sh         lo común a los tres nodos: kernel, containerd, kubeadm, kubelet y kubectl
│   ├── master.sh        kubeadm init, Flannel, usuario de Kubernetes ivan y orden de unión
│   └── worker.sh        kubeadm join y kubectl de ivan
└── generado/            lo crea master.sh; git lo ignora (lleva el token y la clave privada de ivan)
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
| Un cluster de Kubernetes de tres máquinas virtuales | [`Vagrantfile`](Vagrantfile): `k8s-master-ivan`, `k8s-worker1-ivan` y `k8s-worker2-ivan`. Kubernetes 1.37.2 con kubeadm, containerd y la red de pods Flannel |
| Desplegado de forma automatizada | Un solo `vagrant up`. Los scripts de [`scripts/`](scripts) instalan todo; el master deja en `generado/` la orden de unión, y los workers la ejecutan. Ningún paso a mano |
| Crea el usuario `ivan` (Linux) | [`scripts/usuario.sh`](scripts/usuario.sh), en los tres nodos |
| Crea el usuario `ivan` (Kubernetes) | [`scripts/master.sh`](scripts/master.sh): clave y petición de certificado (CSR) con `CN=ivan`, firmada por la CA del cluster. Permisos en [`rbac-ivan.yaml`](rbac-ivan.yaml). El usuario Linux `ivan` tiene esa configuración de `kubectl` en los tres nodos |

## 2. Requisitos

- **Vagrant y VirtualBox**, los de las partes 1 y 3. En pcciberA-09, Vagrant 2.4.9 y VirtualBox 7.1.18.
- **Unos 7 GB de RAM libres** para las tres VMs, y unos 10 GB de disco. Las VMs de las partes 1 y 3 tienen que estar paradas (`vagrant halt` en `1-vagrant`). El cluster kind de la parte 6 puede seguir en marcha: solo gasta 0,8 GB.
- **La red 192.168.56.0/24 de VirtualBox** (`vboxnet0`), la misma de la parte 1. Las IP .41 a .43 no chocan con las de la parte 1 (.31 a .33).
- **Internet en las VMs.** Cada nodo descarga los paquetes de Ubuntu, de Docker (containerd) y de Kubernetes, y las imágenes de `registry.k8s.io` y `ghcr.io` (Flannel). Ninguna sale de Docker Hub, así que el límite de descargas del aula no les afecta.
- **La box `ubuntu/jammy64` 20241002.0.0.** `vagrant up` la descarga sola la primera vez (unos 600 MB). Se puede adelantar con:

  ```bash
  vagrant box add ubuntu/jammy64 --box-version 20241002.0.0 --provider virtualbox
  ```

- **Opcional:** kubectl en el PC, el de la parte 6, para usar el cluster desde fuera de las VMs.

## 3. Levantar

Los comandos se lanzan **dentro de la carpeta `7-cluster`**.

**En clase (Linux MAX):**

```bash
cd 7-cluster
vagrant up
```

**En casa (Windows + WSL):** igual, pero Vagrant se lanza en Windows:

```bash
cd 7-cluster
powershell.exe -Command "vagrant up"
```

- Las VMs se crean **en orden**: master, worker1 y worker2. El master tiene que ir primero, porque deja en `generado/` la orden de unión que usan los workers.
- En clase (13/11/2026), la primera vez, con la descarga de la box, unos 12 minutos. Con la box ya descargada, desde cero (después de `vagrant destroy -f`), 6 minutos.
- La salida de cada worker termina con `kubectl get nodes -o wide` lanzado como `ivan`. Con el último, salen los tres nodos `Ready`.
- Vagrant avisa de que las Guest Additions de la box (6.0.0) no coinciden con VirtualBox (7.1): `If you see shared folder errors...`. Es solo un aviso. La carpeta compartida funciona; si no funcionara, `vagrant up` se pararía con un error de `mount`.

## 4. Comprobar

**1. Los tres nodos, vistos por el usuario `ivan`:**

```bash
vagrant ssh k8s-master-ivan -c "sudo -iu ivan kubectl get nodes -o wide"
```

Salida en clase (13/11/2026), resumida:

```text
NAME               STATUS   ROLES           VERSION   INTERNAL-IP     OS-IMAGE             CONTAINER-RUNTIME
k8s-master-ivan    Ready    control-plane   v1.37.2   192.168.56.41   Ubuntu 22.04.5 LTS   containerd://2.4.2
k8s-worker1-ivan   Ready    <none>          v1.37.2   192.168.56.42   Ubuntu 22.04.5 LTS   containerd://2.4.2
k8s-worker2-ivan   Ready    <none>          v1.37.2   192.168.56.43   Ubuntu 22.04.5 LTS   containerd://2.4.2
```

Las `INTERNAL-IP` tienen que ser las de la red privada. Si saliera `10.0.2.15` (la de la NAT, igual en las tres VMs), el `--node-ip` del kubelet no se habría aplicado.

`sudo -iu ivan` abre una sesión como `ivan` desde la cuenta `vagrant`. `ivan` no tiene contraseña: es la forma de entrar (ver [Decisiones](#6-decisiones)). Si sale `bash: warning: setlocale: LC_ALL: cannot change locale (es_ES.UTF-8)`, es inofensivo: SSH pasa a la VM el idioma del PC, que la VM no tiene instalado. Se quita lanzando `LC_ALL=C.UTF-8 vagrant ssh ...`.

**2. Quién es `ivan` para Kubernetes y qué puede hacer.** Dentro del master, como `ivan`:

```bash
vagrant ssh k8s-master-ivan
sudo -iu ivan
kubectl auth whoami                                 # Username: ivan (certificado X509)
kubectl config get-contexts                         # ivan@cluster-ivan, namespace ivan
kubectl auth can-i create deployments -n ivan       # yes
kubectl auth can-i list pods -n kube-system         # yes (solo lectura)
kubectl auth can-i list nodes                       # yes
kubectl auth can-i delete nodes                     # no
kubectl auth can-i create deployments -n kube-system   # no
kubectl auth can-i get secrets -n kube-system       # no
kubectl auth can-i create namespaces                # no
sudo -n true                                        # sudo: a password is required
cat /etc/kubernetes/admin.conf                      # Permission denied
exit; exit
```

Los once `can-i` probados en clase dieron lo esperado. Con los recursos que no pertenecen a ningún namespace (nodos, namespaces), `kubectl` avisa `Warning: resource 'nodes' is not namespace scoped`: sale porque el contexto de `ivan` tiene un namespace por defecto, y no cambia la respuesta.

**3. El usuario `ivan` en los workers:**

```bash
vagrant ssh k8s-worker1-ivan -c "id ivan; sudo -iu ivan kubectl get nodes"
vagrant ssh k8s-worker2-ivan -c "id ivan; sudo -iu ivan kubectl get nodes"
```

`uid=1002(ivan) gid=1002(ivan) groups=1002(ivan)`, sin el grupo `sudo`, y la lista de los tres nodos.

**4. Los pods del sistema**, como administrador (la cuenta `vagrant` del master):

```bash
vagrant ssh k8s-master-ivan -c "kubectl get pods -A -o wide"
```

Doce pods `1/1 Running`: un `kube-flannel-ds` y un `kube-proxy` en cada nodo, y en el master `etcd`, `kube-apiserver`, `kube-controller-manager`, `kube-scheduler` y dos `coredns`.

**5. La red entre nodos.** `ivan` crea en su namespace un deployment de prueba y comprueba que sus pods se ven entre nodos distintos y a través de un Service:

```bash
vagrant ssh k8s-master-ivan
sudo -iu ivan
kubectl create deployment prueba --image=nginx:1.30.6-alpine --replicas=3
kubectl expose deployment prueba --port 80
kubectl rollout status deploy/prueba
kubectl get pods -o wide                            # los pods, en worker1 y worker2
kubectl exec deploy/prueba -- wget -qO- -T 5 http://<IP de un pod del otro worker> | grep title
kubectl exec deploy/prueba -- wget -qO- -T 5 http://prueba | grep title
kubectl delete deployment,service prueba
```

En clase, las nueve llamadas posibles (cada pod a los otros dos y al Service) devolvieron `<title>Welcome to nginx!</title>`. Los pods de worker1 tenían IP 10.244.1.x y los de worker2 10.244.2.x: cada nodo tiene su subred, y Flannel las une por la red privada. Ninguno cae en el master: kubeadm le pone el *taint* `node-role.kubernetes.io/control-plane:NoSchedule` para que solo ejecute el plano de control.

**6. Opcional: desde el PC**, con kubectl y la configuración de `ivan` que deja el master en `generado/`. `--kubeconfig` la usa solo para ese comando, sin mezclarla con la de la parte 6:

```bash
kubectl --kubeconfig generado/kubeconfig-ivan.yaml get nodes -o wide
kubectl --kubeconfig generado/kubeconfig-ivan.yaml auth whoami
```

Probado en clase: los tres nodos y `Username ivan`. En casa, desde WSL, depende de que WSL llegue a la red 192.168.56.x de VirtualBox **[Comprobar]**; si no llega, se usa desde las VMs, como en los puntos anteriores.

**Capturas:** el enunciado no las pide en esta parte. Si hicieran falta: la terminal con el `kubectl get nodes -o wide` del punto 1 y el `kubectl auth whoami` del punto 2.

## 5. Parar y limpiar

```bash
vagrant halt              # apaga las tres VMs; el cluster se conserva
vagrant up                # las vuelve a encender; no repite los scripts
vagrant destroy -f        # borra las tres VMs y el cluster
```

- **Después de `vagrant halt` y `vagrant up`,** containerd y el kubelet arrancan solos con cada VM, y el cluster vuelve sin hacer nada. Probado en clase: `halt` tardó 32 segundos y `up` 1 minuto y 41 segundos, y al terminar estaban los tres nodos `Ready` y los doce pods del sistema `Running`.
- **`vagrant destroy -f` y otra vez `vagrant up`** montan el cluster desde cero, sin hacer nada más. Probado en clase: el `destroy` tardó 11 segundos, y el `up`, 6 minutos. Salieron los tres nodos `Ready`, un certificado nuevo para `ivan` y `generado/` reescrita con el cluster nuevo.
- **`vagrant provision`** repite los scripts sobre el cluster ya montado, sin romperlo. `kubeadm init`, `kubeadm join` y el certificado de `ivan` solo se hacen la primera vez, y lo demás queda `unchanged`. Probado en clase en el master.
- **Volver a crear un solo worker más tarde.** El token de `generado/join.sh` caduca a las 24 horas, y el cluster aún recuerda el nodo viejo. Sin probar, pero son los pasos de kubeadm:

  ```bash
  vagrant destroy -f k8s-worker1-ivan
  vagrant ssh k8s-master-ivan -c "kubectl delete node k8s-worker1-ivan"     # el cluster olvida el nodo viejo
  vagrant provision k8s-master-ivan --provision-with master                 # orden de unión nueva
  vagrant up k8s-worker1-ivan
  ```

- **`generado/`** se queda en la carpeta después de un `vagrant destroy`. No molesta: el siguiente `vagrant up` crea un master nuevo, que la reescribe antes de que se unan los workers. Se puede borrar a mano (`rm -r generado`).

## 6. Decisiones

- **kubeadm, la herramienta oficial de Kubernetes para montar clusters.** Cada pieza se instala y se ve por separado: containerd, kubelet, el plano de control y la red de pods. La alternativa ligera habría sido k3s, una distribución que trae todo en un binario y monta el cluster con un solo comando.
- **Versiones fijadas,** las mismas en cualquier PC, todas juntas al principio del [`Vagrantfile`](Vagrantfile), que se las pasa a los scripts como variables de entorno:
  - box `ubuntu/jammy64` 20241002.0.0, la última que ha publicado Canonical;
  - Kubernetes 1.37.2 (paquetes `1.37.2-1.1` de `pkgs.k8s.io`), la misma versión que el kubectl del PC;
  - `containerd.io` 2.4.2-4, del repositorio de Docker. El `containerd` de Ubuntu no sirve para fijar versión: Ubuntu solo deja en el índice la última, y una versión fijada dejaría de instalarse en cuanto saliera otra;
  - Flannel v0.28.10, con su manifiesto descargado de la versión publicada en GitHub;
  - `apt-mark hold` sobre `containerd.io`, `kubelet`, `kubeadm` y `kubectl`, para que un `apt upgrade` no los cambie.
- **Jammy (Ubuntu 22.04) y no la focal de la parte 1.** Focal (20.04) ya no tiene soporte estándar, y jammy es la versión más reciente de Ubuntu con box oficial.
- **3 GB para el master y 2 GB para cada worker, con 2 CPUs.** kubeadm pide al menos 2 CPUs en el master y unos 2 GB de RAM por nodo. El master lleva además etcd y el API server. En total son 7 GB, y el PC tiene 31.
- **La red privada en vez de la NAT.** Cada VM de VirtualBox tiene dos tarjetas: la NAT (10.0.2.15, la misma en las tres) y la privada (192.168.56.x). Sin ajustes, Kubernetes y Flannel elegirían la NAT, y los nodos no se verían entre sí. Por eso:
  - el kubelet arranca con `--node-ip` (en `/etc/default/kubelet`), y `kubeadm init` con `--apiserver-advertise-address 192.168.56.41`;
  - Flannel arranca con `--iface`, con el nombre de la tarjeta que tiene la IP privada. `master.sh` lo busca por la IP, en lugar de escribirlo a mano.
- **El usuario Linux `ivan` sin sudo y sin contraseña.**
  - Si tuviera sudo, podría leer `/etc/kubernetes/admin.conf` y saltarse sus permisos de Kubernetes.
  - Sin contraseña no hay ninguna credencial escrita en el repositorio. Se entra desde la cuenta `vagrant` con `sudo -iu ivan`.
- **El usuario de Kubernetes `ivan`, con un certificado firmado por el propio cluster.** Kubernetes no guarda usuarios: un usuario es el nombre (`CN`) de un certificado firmado por la CA del cluster. `master.sh`:
  1. genera una clave y una petición de certificado (CSR) con `CN=ivan`;
  2. la envía al cluster como objeto `CertificateSigningRequest` y la aprueba con `kubectl certificate approve`;
  3. con el certificado firmado, válido un año, crea la configuración de `kubectl` de `ivan`: el cluster `cluster-ivan`, sus credenciales y el namespace `ivan` por defecto.

  La clave privada solo queda dentro de esa configuración, con permisos 600: en `/home/ivan/.kube/config` de cada nodo y en `generado/`.
- **Los permisos de `ivan` ([`rbac-ivan.yaml`](rbac-ivan.yaml)), los mínimos para trabajar:**
  - administrador de su namespace `ivan` (el ClusterRole `admin` de Kubernetes, con un RoleBinding);
  - lectura en todo el cluster (el ClusterRole `view`, que no incluye los secretos);
  - un ClusterRole propio, `ver-nodos`, porque los nodos no están en `view`.

  No puede borrar nodos, tocar `kube-system`, crear namespaces ni darse más permisos. La cuenta `vagrant` del master sí es administradora del cluster.
- **La configuración de administrador sigue solo para root** (`/etc/kubernetes/admin.conf`, 600), con una copia para la cuenta `vagrant`, que ya es administradora de la VM.
- **Sin token fijo.** El master crea uno nuevo con `kubeadm token create --print-join-command` y lo deja en `generado/join.sh`, en la carpeta compartida `/vagrant`. Los workers lo ejecutan. La orden lleva además la huella (*hash*) de la CA del cluster, y el worker comprueba con ella que se une al master correcto. `generado/` está en el `.gitignore` y sus archivos tienen permisos 600.
- **Flannel como red de pods:** es la más sencilla y la que usa la red `10.244.0.0/16` de `--pod-network-cidr`. Sus imágenes están en `ghcr.io`, no en Docker Hub.
- **Scripts que se pueden repetir:** cada paso que solo debe ocurrir una vez (`kubeadm init`, `kubeadm join`, el certificado) mira antes si ya está hecho. Con `set -euo pipefail`, cualquier fallo para el script y `vagrant up` lo muestra en rojo, en vez de seguir con un cluster a medias.

[Volver al índice](../README.md)
