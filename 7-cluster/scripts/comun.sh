#!/usr/bin/env bash
# Prepara un nodo (master o worker) para Kubernetes: sin swap, módulos y red del kernel,
# containerd como motor de contenedores, y kubeadm, kubelet y kubectl en las versiones fijadas del Vagrantfile.
set -euo pipefail
NODE_IP="$1"
export DEBIAN_FRONTEND=noninteractive

# 1) Sin swap: el kubelet no arranca si la hay
swapoff -a
sed -i '/\sswap\s/ s/^#*/#/' /etc/fstab

# 2) Módulos y parámetros de red del kernel que necesitan containerd y la red de pods
cat > /etc/modules-load.d/k8s.conf <<EOF
overlay
br_netfilter
EOF
modprobe overlay
modprobe br_netfilter
cat > /etc/sysctl.d/k8s.conf <<EOF
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sysctl --system >/dev/null

# 3) Repositorios de Docker (containerd.io) y de Kubernetes (pkgs.k8s.io), con sus claves
apt-get update -q
apt-get install -y -q ca-certificates curl gpg
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu jammy stable" \
  > /etc/apt/sources.list.d/docker.list
K8S_RAMA="v${K8S_VERSION%.*}"   # 1.37.2 -> v1.37: pkgs.k8s.io tiene un repositorio por versión menor
curl -fsSL "https://pkgs.k8s.io/core:/stable:/${K8S_RAMA}/deb/Release.key" | gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes.gpg] https://pkgs.k8s.io/core:/stable:/${K8S_RAMA}/deb/ /" \
  > /etc/apt/sources.list.d/kubernetes.list
apt-get update -q

# 4) containerd, con el driver de cgroups de systemd (el mismo que usa el kubelet)
apt-get install -y -q --allow-change-held-packages "containerd.io=${CONTAINERD_PAQUETE}"
containerd config default > /etc/containerd/config.toml   # el config.toml del paquete desactiva CRI
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
grep -q 'SystemdCgroup = true' /etc/containerd/config.toml
systemctl restart containerd

# 5) kubeadm, kubelet y kubectl, retenidos para que un apt upgrade no los cambie
apt-get install -y -q --allow-change-held-packages \
  "kubelet=${K8S_PAQUETE}" "kubeadm=${K8S_PAQUETE}" "kubectl=${K8S_PAQUETE}"
apt-mark hold containerd.io kubelet kubeadm kubectl

# 6) El kubelet anuncia la IP de la red privada. Sin esto usaría la de la NAT (10.0.2.15, igual en los tres nodos)
echo "KUBELET_EXTRA_ARGS=--node-ip=${NODE_IP}" > /etc/default/kubelet
systemctl enable kubelet
systemctl restart kubelet
