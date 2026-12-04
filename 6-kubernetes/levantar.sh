#!/usr/bin/env bash
# Parte 6 - Ivan: crea el cluster kind y despliega en él los siete contenedores, con un solo comando.
# Se lanza desde esta carpeta:  ./levantar.sh   (o, si no tiene permiso de ejecución: bash levantar.sh)
# Son tres órdenes, que también se pueden lanzar a mano una detrás de otra.
set -euo pipefail    # si una orden falla, el script se para ahí y no sigue
cd "$(dirname "$0")" # los archivos se buscan junto al script, se lance desde donde se lance

# 1) El cluster: un nodo con Kubernetes 1.37.0 y los puertos 9091, 9092 y 5601 abiertos en el PC
kind create cluster --config kind-ivan.yaml

# 2) Los siete contenedores: los 21 objetos de ivan-k8s.yaml
kubectl apply -f ivan-k8s.yaml

# 3) Esperar a que los siete estén listos (en clase, unos 2 minutos; en casa, hasta 12)
kubectl -n ivan rollout status deploy/postgres deploy/adminer deploy/php deploy/apache \
  deploy/elasticsearch deploy/kibana ds/fluentd --timeout=20m

echo
echo "Listo:  la app en http://localhost:9092  ·  Adminer en http://localhost:9091  ·  Kibana en http://localhost:5601"
