#!/usr/bin/env bash
# Crea el cluster en el master con kubeadm, instala la red de pods (Flannel), crea el usuario de
# Kubernetes ivan (certificado firmado por el cluster + permisos de rbac-ivan.yaml) y deja en
# /vagrant/generado la orden de unión para los workers y la configuración de kubectl de ivan.
set -euo pipefail
NODE_IP="$1"; USUARIO="$2"
GENERADO=/vagrant/generado
export KUBECONFIG=/etc/kubernetes/admin.conf

# 1) Plano de control, solo la primera vez
if [ ! -f /etc/kubernetes/admin.conf ]; then
  kubeadm init \
    --kubernetes-version "v${K8S_VERSION}" \
    --apiserver-advertise-address "$NODE_IP" \
    --pod-network-cidr 10.244.0.0/16
fi

# kubectl de administrador para la cuenta vagrant (que ya es administradora de la VM)
install -d -o vagrant -g vagrant -m 700 /home/vagrant/.kube
install -o vagrant -g vagrant -m 600 /etc/kubernetes/admin.conf /home/vagrant/.kube/config

# 2) Red de pods: Flannel, por la tarjeta de la red privada (por defecto usaría la de la NAT)
IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ "^" ip "/" {print $2}')
[ -n "$IFACE" ] || { echo "No hay ninguna tarjeta con la IP $NODE_IP" >&2; exit 1; }
curl -fsSL "https://github.com/flannel-io/flannel/releases/download/v${FLANNEL_VERSION}/kube-flannel.yml" \
  | sed "s|- --kube-subnet-mgr|- --kube-subnet-mgr\n        - --iface=${IFACE}|" \
  | kubectl apply -f -
kubectl wait --for=condition=Ready "node/$(hostname)" --timeout=300s

# 3) Permisos del usuario de Kubernetes ivan: su namespace y lo que puede hacer
kubectl apply -f /vagrant/rbac-ivan.yaml

# 4) Usuario de Kubernetes ivan: clave y petición de certificado (CSR) con CN=ivan, firmada por la CA del cluster.
#    Se hace solo si el usuario Linux ivan aún no tiene su configuración de kubectl.
if [ ! -f "/home/$USUARIO/.kube/config" ]; then
  TMP=$(mktemp -d)
  openssl genrsa -out "$TMP/$USUARIO.key" 2048
  openssl req -new -key "$TMP/$USUARIO.key" -subj "/CN=$USUARIO" -out "$TMP/$USUARIO.csr"
  kubectl delete csr "$USUARIO" --ignore-not-found
  kubectl apply -f - <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: $USUARIO
spec:
  request: $(base64 -w0 < "$TMP/$USUARIO.csr")
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 31536000   # un año
  usages: ["client auth"]
EOF
  kubectl certificate approve "$USUARIO"
  for _ in $(seq 30); do   # el controlador tarda un momento en firmarla
    CERT=$(kubectl get csr "$USUARIO" -o jsonpath='{.status.certificate}')
    [ -n "$CERT" ] && break
    sleep 2
  done
  [ -n "$CERT" ] || { echo "El cluster no ha firmado el certificado de $USUARIO" >&2; exit 1; }
  echo "$CERT" | base64 -d > "$TMP/$USUARIO.crt"

  # Configuración de kubectl de ivan: el cluster, su certificado y su namespace por defecto
  K="kubectl config --kubeconfig $TMP/config"
  $K set-cluster cluster-ivan --server "https://$NODE_IP:6443" \
    --certificate-authority /etc/kubernetes/pki/ca.crt --embed-certs
  $K set-credentials "$USUARIO" --client-certificate "$TMP/$USUARIO.crt" \
    --client-key "$TMP/$USUARIO.key" --embed-certs
  $K set-context "$USUARIO@cluster-ivan" --cluster cluster-ivan --user "$USUARIO" --namespace "$USUARIO"
  $K use-context "$USUARIO@cluster-ivan"

  install -d -o "$USUARIO" -g "$USUARIO" -m 700 "/home/$USUARIO/.kube"
  install -o "$USUARIO" -g "$USUARIO" -m 600 "$TMP/config" "/home/$USUARIO/.kube/config"
  rm -r "$TMP"
fi

# 5) Para los workers: la configuración de ivan y una orden de unión nueva (el token caduca a las 24 horas)
#    Los dos con permisos 600: uno lleva la clave privada de ivan y el otro el token
mkdir -p "$GENERADO"
install -m 600 "/home/$USUARIO/.kube/config" "$GENERADO/kubeconfig-$USUARIO.yaml"
kubeadm token create --print-join-command | install -m 600 /dev/stdin "$GENERADO/join.sh"

sudo -iu "$USUARIO" kubectl get nodes -o wide
