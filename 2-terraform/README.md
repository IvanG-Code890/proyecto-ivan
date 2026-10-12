# Parte 2 — Terraform: tres máquinas en AWS o Proxmox (1 punto)

**Estado:** pendiente; el profesor indicará si se hace en AWS o en Proxmox.

## Qué pide el enunciado

Los archivos de Terraform necesarios para crear tres máquinas virtuales Linux:

| Máquina | Nombre del host | Al crearse |
| --- | --- | --- |
| BBDDivan | servidorBBDDivan | Instala `python-pip` (ver nota) |
| WEB2ivan | servidorWebivan | Instala `nginx` |
| WEB3ivan | servidorWeb2ivan | Actualiza todos los paquetes e instala `apache2` |

Nota: el paquete `python-pip` no existe en Ubuntu 20.04 ni en versiones posteriores, así que se instala `python3-pip`.

Este README se completará al terminar la parte con seis apartados: qué cumple, requisitos, levantar, comprobar, parar y limpiar, y decisiones.

[Volver al índice](../README.md)
