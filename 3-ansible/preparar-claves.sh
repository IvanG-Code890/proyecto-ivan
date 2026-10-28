#!/usr/bin/env bash
# Parte 3 - Ivan
# Copia las claves SSH que Vagrant generó para WEB0ivan y WEB1ivan a ~/.ssh/vagrant con permisos 600.
# Lanzarlo después de cada "vagrant up" de la parte 1 que cree las VMs de nuevo: al recrearlas, las claves cambian.
# Hace falta porque en casa (WSL, carpeta en /mnt/c) los archivos aparecen con permisos 777 y ssh rechaza la clave.
set -euo pipefail
cd "$(dirname "$0")"
ORIGEN=../1-vagrant/.vagrant/machines
mkdir -p ~/.ssh/vagrant
chmod 700 ~/.ssh ~/.ssh/vagrant
cp "$ORIGEN/WEB0ivan/virtualbox/private_key" ~/.ssh/vagrant/web0ivan
cp "$ORIGEN/WEB1ivan/virtualbox/private_key" ~/.ssh/vagrant/web1ivan
chmod 600 ~/.ssh/vagrant/web0ivan ~/.ssh/vagrant/web1ivan
echo "Claves copiadas en ~/.ssh/vagrant"
