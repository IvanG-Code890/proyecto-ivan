#!/usr/bin/env bash
# Une el worker al cluster con la orden que dejó el master en /vagrant/generado
# y da al usuario Linux ivan su configuración de kubectl (el usuario de Kubernetes ivan).
set -euo pipefail
USUARIO="$1"
GENERADO=/vagrant/generado

if [ ! -f "$GENERADO/join.sh" ] || [ ! -f "$GENERADO/kubeconfig-$USUARIO.yaml" ]; then
  echo "Falta $GENERADO/join.sh: levanta antes el master (vagrant up k8s-master-ivan)" >&2
  exit 1
fi

# 1) Unirse al cluster, solo la primera vez
if [ ! -f /etc/kubernetes/kubelet.conf ]; then
  bash "$GENERADO/join.sh"
fi

# 2) kubectl para ivan, con sus credenciales (no las de administrador)
install -d -o "$USUARIO" -g "$USUARIO" -m 700 "/home/$USUARIO/.kube"
install -o "$USUARIO" -g "$USUARIO" -m 600 "$GENERADO/kubeconfig-$USUARIO.yaml" "/home/$USUARIO/.kube/config"

# 3) Esperar a que el nodo esté Ready, comprobándolo ya como ivan
sudo -iu "$USUARIO" kubectl wait --for=condition=Ready "node/$(hostname)" --timeout=300s
sudo -iu "$USUARIO" kubectl get nodes -o wide
