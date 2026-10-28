# Proyecto parte 2 - Ivan: datos de las VMs al terminar el apply

output "maquinas" {
  description = "Nombre de cada VM con su ID, hostname e IP"
  value = {
    for nombre, vm in local.vms : nombre => {
      vm_id    = vm.vm_id
      hostname = vm.hostname
      ip       = vm.ip
      ssh      = "ssh ubuntu@${vm.ip}"
    }
  }
}
