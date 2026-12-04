# Proyecto parte 7 - Ivan: datos de los nodos al terminar el apply

output "nodos" {
  description = "Nombre de cada nodo con su ID, IP, rol y cómo entrar"
  value = {
    for nombre, n in local.nodos : nombre => {
      vm_id = n.vm_id
      ip    = n.ip
      rol   = n.rol
      ssh   = "ssh ${local.usuario}@${n.ip}"
    }
  }
}

output "aplicacion" {
  description = "La página con el nombre del autor: el NodePort 30080 está abierto en los tres nodos"
  value       = [for n in local.nodos : "http://${n.ip}:30080"]
}
