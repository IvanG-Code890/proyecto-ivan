#!/usr/bin/env bash
# Parte 6 - Ivan: despliega los siete contenedores de ivan-k8s.yaml.
#  - Con kind (el PC): en el cluster kind "ivan", y antes crea el cluster si no existe.
#  - Sin kind (por ejemplo, dentro del master de otro cluster, con "vagrant ssh controlplane"): en el cluster
#    que ya usa kubectl, sin crear nada.
# Se lanza desde esta carpeta:  ./levantar.sh   (o, si no tiene permiso de ejecución: bash levantar.sh)
# Sirve desde cero (sin cluster) y después de borrar solo lo desplegado (kubectl delete -f ivan-k8s.yaml).
set -euo pipefail    # si una orden falla, el script se para ahí y no sigue
cd "$(dirname "$0")" # los archivos se buscan junto al script, se lance desde donde se lance

if command -v kind >/dev/null; then con_kind=si; else con_kind=no; fi

# 1) El cluster
if [ "$con_kind" = si ]; then
  # Con kind: un nodo con Kubernetes 1.37.0 y los puertos 9091, 9092 y 5601 abiertos en el PC
  if kind get clusters 2>/dev/null | grep -x ivan >/dev/null; then
    echo "El cluster \"ivan\" ya existe: no se crea otra vez, solo se despliega"
    # Los puertos solo se abren al crear el cluster: uno creado antes del 04/12/2026 no los tiene
    if ! docker inspect -f '{{json .HostConfig.PortBindings}}' ivan-control-plane | grep '"HostPort":"9092"' >/dev/null; then
      echo "Este cluster no tiene abiertos los puertos 9091, 9092 y 5601. Bórralo y vuelve a lanzar el script:" >&2
      echo "  kind delete cluster --name ivan && ./levantar.sh" >&2
      exit 1
    fi
    docker start ivan-control-plane >/dev/null   # por si el nodo estaba parado (si ya está en marcha, no hace nada)
    kind export kubeconfig --name ivan            # kubectl, al contexto kind-ivan
    # Espera a que la API del cluster conteste (tras arrancar el nodo, unos segundos); si en 2 minutos no, se para
    timeout 120 bash -c 'until kubectl get --raw=/readyz >/dev/null 2>&1; do sleep 2; done'
  else
    kind create cluster --config kind-ivan.yaml
  fi
else
  # Sin kind: el cluster ya existe. Solo se comprueba que kubectl llega a él (y se ven sus nodos)
  echo "No hay kind: se despliega en el cluster que ya usa kubectl"
  if ! kubectl get nodes; then
    echo "kubectl no llega al cluster. Si este usuario no tiene su configuración, prueba con la de root:" >&2
    echo "  sudo KUBECONFIG=/etc/kubernetes/admin.conf bash levantar.sh" >&2
    exit 1
  fi
fi

# 2) Los siete contenedores: los 21 objetos de ivan-k8s.yaml
kubectl apply -f ivan-k8s.yaml

# 3) Esperar a que los siete estén listos (en clase, unos 2 minutos; en casa, más de 10 si las descargas van lentas)
#    Los seis Deployments con "kubectl wait" y no con "rollout status": ese se rinde a los 10 minutos sin
#    quedar listo (el progressDeadlineSeconds de cada Deployment), aunque se le den 20. Fluentd es un DaemonSet.
#    Se nombran los seis, y no "--all": con "--all" esperaría también a cualquier otro Deployment del namespace
#    ivan que no sea de esta parte (en otro cluster puede haberlos)
kubectl -n ivan wait --for=condition=Available --timeout=20m \
  deployment/postgres deployment/adminer deployment/php deployment/apache deployment/elasticsearch deployment/kibana
kubectl -n ivan rollout status ds/fluentd --timeout=20m

# 4) Dónde entrar: con kind, por los puertos que abre en el PC; en otro cluster, por los NodePort de un nodo
echo
if [ "$con_kind" = si ]; then
  echo "Listo:  la app en http://localhost:9092  ·  Adminer en http://localhost:9091  ·  Kibana en http://localhost:5601"
else
  ip=$(kubectl -n ivan get pod -l app=apache -o jsonpath='{.items[0].status.hostIP}')   # el nodo de Apache (vale cualquiera)
  echo "Listo:  la app en http://$ip:30092  ·  Adminer en http://$ip:30091  ·  Kibana en http://$ip:30601"
fi
