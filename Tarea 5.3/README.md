# Tarea 5.3: Proyecto Integrador de Virtualización de Servicios y Migración de Infraestructura

Esta carpeta contiene la memoria técnica final, el manual de reconstrucción y la arquitectura completa en código (**IaC**, aprovisionamiento de servicios, automatización de **snapshots/restauración** y exportación **OVA/OVF 2.0**) para el proyecto integrador de la **Unidad 5: Virtualización**.

## Estructura del Proyecto

```text
Tarea 5.3/
├── Tarea_5.3_Memoria_Tecnica_Proyecto_Integrador.md  # Memoria técnica final (inventario, topología, bitácora RTO/RPO y desempeño)
├── MANUAL_RECONSTRUCCION.md                          # Manual paso a paso de reconstrucción IaC y migración OVA/OVF
├── README.md                                         # Guía principal del repositorio
├── Vagrantfile                                       # Topología completa multi-nodo (srv-core, srv-web, srv-data, cli-test)
├── configs/
│   ├── corp.local.zone                               # Archivo de zona DNS de referencia (BIND9)
│   └── nginx-corp-https.conf                         # Configuración de referencia Nginx HTTPS (TLS 1.3)
└── scripts/
    ├── provision-core-dns-dhcp.sh                    # Aprovisionamiento de BIND9 (DNS), ISC DHCP y Router/UFW
    ├── provision-data-db-storage.sh                  # Aprovisionamiento de MariaDB, NFSv4 y Samba SMB3 + disco thin 30 GB
    ├── provision-web-https.sh                        # Aprovisionamiento de Nginx HTTPS TLS 1.3, PHP-FPM y montaje NFSv4
    ├── provision-client.sh                           # Aprovisionamiento de cli-test (DHCP) y suite de pruebas E2E
    ├── contingencia-snapshots.ps1                    # Automatización de snapshots, inyección de fallo, rollback y medición RTO
    └── export-appliance-ova.ps1                      # Exportación OVA/OVF 2.0 con manifiesto SHA-256 para migración
```

## Inicio Rápido

```powershell
# 1. Desplegar toda la infraestructura virtualizada
vagrant up

# 2. Ejecutar verificación extremo a extremo desde el cliente DHCP
vagrant ssh cli-test -c "sudo /usr/local/bin/test-integrador.sh"

# 3. Ejecutar prueba controlada de contingencia con snapshots
.\scripts\contingencia-snapshots.ps1

# 4. Exportar appliances OVA (OVF 2.0) para migración
.\scripts\export-appliance-ova.ps1
```

Consulta [`MANUAL_RECONSTRUCCION.md`](./MANUAL_RECONSTRUCCION.md) para instrucciones detalladas de despliegue e importación en VirtualBox, Proxmox VE y VMware ESXi/Workstation.
