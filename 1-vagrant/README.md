# Parte 1 — Vagrant: tres máquinas virtuales (1 punto)

**Estado:** pendiente.

## Qué pide el enunciado

Un `Vagrantfile` que cree tres máquinas virtuales basadas en `ubuntu/focal64`. La redirección de puertos va del puerto de la VM al del host.

| Máquina | Nombre del host | RAM | CPUs | Redirección de puerto | IP en la red privada | Al crearse |
| --- | --- | --- | --- | --- | --- | --- |
| BBDDivan | servidorBBDDivan | 2048 MB | 2 | 3306 → 33060 | 192.168.56.31 | Instala `python3-pip` |
| WEB0ivan | servidorWebivan | 1024 MB | 2 | 80 → 8080 | 192.168.56.32 | Instala `default-jre` |
| WEB1ivan | servidorWeb2ivan | 2048 MB | 2 | 80 → 9090 | 192.168.56.33 | Actualiza todos los paquetes |

Este README se completará al terminar la parte con seis apartados: qué cumple, requisitos, levantar, comprobar, parar y limpiar, y decisiones.

[Volver al índice](../README.md)
