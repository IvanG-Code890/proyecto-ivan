#!/usr/bin/env bash
# Crea el usuario Linux indicado (ivan) en el nodo: con su carpeta personal y bash, sin contraseña y sin sudo.
# Se entra desde la cuenta vagrant con "sudo -iu ivan". En Kubernetes solo puede lo que le da rbac-ivan.yaml:
# con sudo podría leer la configuración de administrador y saltarse esos permisos.
set -euo pipefail
USUARIO="$1"

if ! id "$USUARIO" &>/dev/null; then
  useradd --create-home --shell /bin/bash "$USUARIO"
fi
id "$USUARIO"
