# Proyecto parte 2 - Ivan: tres VMs Linux en Proxmox con Terraform
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.116.0" # versión fijada: la misma en cualquier PC (y en .terraform.lock.hcl)
    }
  }
}

provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  insecure  = true # el Proxmox de clase usa un certificado autofirmado
}

# Las tres máquinas del enunciado: nombre de la VM => datos de cada una
locals {
  vms = {
    BBDDivan = {
      vm_id    = 201
      hostname = "servidorBBDDivan"
      ip       = "172.16.90.161"
      upgrade  = false
      packages = ["python-pip"] # existe en la plantilla Ubuntu 22.04 (universe); no se puede instalar junto a python3-pip
    }
    WEB2ivan = {
      vm_id    = 202
      hostname = "servidorWebivan"
      ip       = "172.16.90.162"
      upgrade  = false
      packages = ["nginx"]
    }
    WEB3ivan = {
      vm_id    = 203
      hostname = "servidorWeb2ivan"
      ip       = "172.16.90.163"
      upgrade  = true # actualizar todos los paquetes
      packages = ["apache2"]
    }
  }

  apt = "sudo DEBIAN_FRONTEND=noninteractive apt-get -y -o DPkg::Lock::Timeout=300"
}

resource "proxmox_virtual_environment_vm" "vm" {
  for_each = local.vms

  name      = each.key # nombre de la máquina en Proxmox
  vm_id     = each.value.vm_id
  node_name = var.proxmox_node
  tags      = ["ivan", "parte2"]
  started   = true

  clone {
    vm_id   = var.template_id
    full    = true
    retries = 3 # las tres VMs se clonan a la vez de la misma plantilla
  }

  # La imagen no trae qemu-guest-agent: con el agente activado, Terraform esperaría su respuesta
  agent {
    enabled = false
  }

  cpu {
    cores = 1
  }

  memory {
    dedicated = 1024
  }

  network_device {
    bridge = "vmbr0"
    model  = "virtio"
  }

  # cloud-init de Proxmox: red, DNS y usuario con la clave SSH
  initialization {
    dns {
      servers = [var.gateway, "8.8.8.8"]
    }
    ip_config {
      ipv4 {
        address = "${each.value.ip}/24"
        gateway = var.gateway
      }
    }
    user_account {
      username = "ubuntu"
      keys     = [trimspace(file(pathexpand(var.ssh_public_key)))]
    }
  }

  # Hostname y paquetes: Terraform entra por SSH en cuanto la VM arranca
  provisioner "remote-exec" {
    inline = concat(
      [
        "#!/bin/bash",
        "set -eu",
        # Espera al primer arranque de cloud-init (Proxmox actualiza ahí los paquetes)
        "cloud-init status --wait > /dev/null || true",
        # Y a las actualizaciones automáticas de Ubuntu (apt-daily y apt-daily-upgrade), que ocupan apt:
        # que no empiecen ahora (vuelven al reiniciar) y esperar a las que ya habían empezado
        "sudo systemctl stop apt-daily.timer apt-daily-upgrade.timer",
        "while systemctl show -p ActiveState --value apt-daily.service apt-daily-upgrade.service | grep -q activating; do sleep 5; done",
        # Proxmox pone como hostname el nombre de la VM: se cambia y se protege de cloud-init
        "sudo hostnamectl set-hostname ${each.value.hostname}",
        "echo 'preserve_hostname: true' | sudo tee /etc/cloud/cloud.cfg.d/99-hostname-ivan.cfg > /dev/null",
        "echo '127.0.1.1 ${each.value.hostname}' | sudo tee -a /etc/hosts /etc/cloud/templates/hosts.debian.tmpl > /dev/null",
        "${local.apt} update",
      ],
      each.value.upgrade ? ["${local.apt} -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold full-upgrade"] : [],
      ["${local.apt} install ${join(" ", each.value.packages)}"],
    )

    connection {
      type        = "ssh"
      user        = "ubuntu"
      host        = each.value.ip
      private_key = file(pathexpand(var.ssh_private_key))
      timeout     = "10m"
    }
  }
}
