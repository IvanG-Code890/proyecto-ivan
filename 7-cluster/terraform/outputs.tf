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

output "siguiente_paso" {
  description = "Lo que se lanza después de terraform apply"
  value       = "cd ../ansible && ansible-playbook -i hosts cluster.yml"
}
