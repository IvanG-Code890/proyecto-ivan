# Proyecto parte 7 - Ivan: variables (lo que cambia de un Proxmox a otro)

variable "proxmox_api_token" {
  description = "Token de la API de Proxmox: usuario@realm!id=secreto. Va en terraform.tfvars, que no se sube"
  type        = string
  sensitive   = true
}

variable "proxmox_endpoint" {
  description = "URL de la API de Proxmox"
  type        = string
  default     = "https://172.16.90.200:8006/"
}

variable "proxmox_node" {
  description = "Nodo de Proxmox donde se crean las VMs"
  type        = string
  default     = "pve"
}

variable "template_id" {
  description = "ID de la plantilla Ubuntu 22.04 con cloud-init que se clona"
  type        = number
  default     = 500
}

variable "datastore" {
  description = "Almacenamiento de los discos: el mismo que el de la plantilla"
  type        = string
  default     = "almacen1"
}

variable "disco_gb" {
  description = "Tamaño del disco de cada nodo, en GB (la plantilla trae 4,3)"
  type        = number
  default     = 20
}

variable "gateway" {
  description = "Puerta de enlace de la red de las VMs (vmbr0)"
  type        = string
  default     = "172.16.90.2"
}

variable "ssh_public_key" {
  description = "Clave pública que cloud-init mete en el usuario ivan de cada VM"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "ssh_private_key" {
  description = "Clave privada con la que entra Ansible (se escribe en el inventario)"
  type        = string
  default     = "~/.ssh/id_rsa"
}
