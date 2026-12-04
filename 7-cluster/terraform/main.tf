# Proyecto parte 7 - Ivan: las tres VMs del cluster Kubernetes en Proxmox, con el usuario ivan
# Terraform crea las máquinas, escribe el inventario de Ansible (../ansible/hosts) y lanza Ansible
# (../ansible/cluster.yml), que instala Kubernetes: todo con un solo terraform apply.
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.116.0" # el mismo que la parte 2 (versión fijada también en .terraform.lock.hcl)
    }
    local = {
      source  = "hashicorp/local"
      version = "2.9.1" # escribe el inventario de Ansible
    }
  }
}

provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  insecure  = true # el Proxmox de clase usa un certificado autofirmado
}

locals {
  usuario = "ivan" # usuario Linux de las tres VMs (cloud-init): con la clave SSH, sin contraseña y con sudo

  # Los tres nodos: nombre de la VM (y hostname, y nombre del nodo en Kubernetes) => datos
  nodos = {
    k8s-master-ivan  = { vm_id = 301, ip = "172.16.90.171", memoria = 3072, rol = "master" }
    k8s-worker1-ivan = { vm_id = 302, ip = "172.16.90.172", memoria = 2048, rol = "workers" }
    k8s-worker2-ivan = { vm_id = 303, ip = "172.16.90.173", memoria = 2048, rol = "workers" }
  }
}

resource "proxmox_virtual_environment_vm" "nodo" {
  for_each = local.nodos

  name      = each.key # Proxmox lo pasa a cloud-init como hostname
  vm_id     = each.value.vm_id
  node_name = var.proxmox_node
  tags      = ["ivan", "parte7", each.value.rol]
  started   = true

  clone {
    vm_id   = var.template_id
    full    = true
    retries = 3 # las tres VMs se clonan a la vez de la misma plantilla
  }

  # La plantilla no trae qemu-guest-agent: con el agente activado, Terraform esperaría su respuesta
  agent {
    enabled = false
  }

  cpu {
    cores = 2      # kubeadm exige al menos 2 CPUs
    type  = "host" # la CPU real, no el modelo genérico qemu64 de la plantilla
  }

  memory {
    dedicated = each.value.memoria
  }

  # El disco de la plantilla (4,3 GB) se agranda: Kubernetes necesita sitio para las imágenes
  # y marca el nodo con DiskPressure si queda menos de un 10-15 % libre
  disk {
    datastore_id = var.datastore # el mismo almacenamiento que la plantilla: así no se mueve el disco
    interface    = "scsi0"
    file_format  = "raw"
    size         = var.disco_gb
  }

  network_device {
    bridge = "vmbr0"
    model  = "virtio"
  }

  # cloud-init de Proxmox: red, DNS y el usuario ivan con la clave SSH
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
      username = local.usuario
      keys     = [trimspace(file(pathexpand(var.ssh_public_key)))]
    }
  }
}

# Inventario de Ansible con los grupos master y workers. Se escribe cuando las VMs ya existen
resource "local_file" "inventario" {
  filename        = "${path.module}/../ansible/hosts"
  file_permission = "0644"
  content = templatefile("${path.module}/inventario.tftpl", {
    nodos   = { for nombre, vm in proxmox_virtual_environment_vm.nodo : nombre => local.nodos[vm.name] }
    usuario = local.usuario
    clave   = var.ssh_private_key
  })
}

# Kubernetes lo instala Ansible: el mismo terraform apply lanza el playbook en cuanto existen las VMs y
# el inventario. Si un apply vuelve a crear alguna VM, el playbook se lanza otra vez (se puede repetir:
# lo que ya está hecho no cambia). A mano también se puede: cd ../ansible && ansible-playbook -i hosts cluster.yml
resource "terraform_data" "cluster" {
  depends_on = [local_file.inventario]

  provisioner "local-exec" {
    working_dir = "${path.module}/../ansible"
    command     = "ansible-playbook -i hosts cluster.yml"
    environment = {
      ANSIBLE_NOCOWS      = "1" # en el PC de clase está cowsay: sin esto, Ansible dibuja una vaca en cada tarea
      ANSIBLE_FORCE_COLOR = "1" # los colores de Ansible (ok, changed, failed) también dentro de Terraform
    }
  }

  lifecycle {
    replace_triggered_by = [proxmox_virtual_environment_vm.nodo]
  }
}
