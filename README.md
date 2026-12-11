# Unidad 5: Virtualización

**Competencia específica:** Conoce, implementa y gestiona la virtualización de servidores de distintos sistemas operativos para el manejo en distintos escenarios de red.

---

## Estructura del Repositorio

| Carpeta | Actividad | Entregable Principal (`.md`) | Código / Automatización Incluida |
| :--- | :--- | :--- | :--- |
| [`Tarea 5.1/`](./Tarea%205.1/) | Estudio analítico de arquitecturas de virtualización e hipervisores | [`Tarea_5.1_Estudio_Analitico_Virtualizacion.md`](./Tarea%205.1/Tarea_5.1_Estudio_Analitico_Virtualizacion.md) | Diagramas Mermaid de arquitecturas Tipo 1, Tipo 2, KVM/QEMU y Contenedores + tablas comparativas |
| [`Tarea 5.2/`](./Tarea%205.2/) | Despliegue de entorno virtualizado y gestión de redes virtuales (Bridge / NAT / Host-Only) | [`Tarea_5.2_Reporte_Redes_Virtuales.md`](./Tarea%205.2/Tarea_5.2_Reporte_Redes_Virtuales.md) | `Vagrantfile` (VirtualBox), scripts Bash de aprovisionamiento y verificación, script PowerShell de **Hyper-V** y definiciones XML de **KVM/libvirt** |
| [`Tarea 5.3/`](./Tarea%205.3/) | Proyecto integrador de virtualización de servicios y migración de infraestructura | [`Tarea_5.3_Memoria_Tecnica_Proyecto_Integrador.md`](./Tarea%205.3/Tarea_5.3_Memoria_Tecnica_Proyecto_Integrador.md) | `Vagrantfile` multi-nodo (DNS, DHCP, HTTPS, MariaDB, NFSv4/Samba), scripts de **snapshots/restauración**, exportación **OVA/OVF 2.0** y [`MANUAL_RECONSTRUCCION.md`](./Tarea%205.3/MANUAL_RECONSTRUCCION.md) |

---

## Cómo Usar Este Repositorio

1. Consulta la documentación teórica y matrices técnicas en [`Tarea 5.1/README.md`](./Tarea%205.1/README.md).
2. Despliega los laboratorios de redes virtuales (Bridged, NAT, Host-Only y Red Interna) siguiendo [`Tarea 5.2/README.md`](./Tarea%205.2/README.md).
3. Reconstruye la infraestructura completa de servicios o migra mediante appliances OVA/OVF siguiendo [`Tarea 5.3/MANUAL_RECONSTRUCCION.md`](./Tarea%205.3/MANUAL_RECONSTRUCCION.md).
