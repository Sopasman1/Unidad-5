# Unidad 5 – Tarea 5.3: Memoria Técnica Final del Proyecto Integrador de Virtualización de Servicios y Migración de Infraestructura

| Campo | Detalle |
| :--- | :--- |
| **Unidad** | Unidad 5: Virtualización |
| **Actividad** | Tarea 5.3 – Proyecto integrador de virtualización de servicios y migración de infraestructura |
| **Competencia específica** | Conoce, implementa y gestiona la virtualización de servidores de distintos sistemas operativos para el manejo en distintos escenarios de red. |
| **Servicios integrados** | DNS (BIND9), DHCP (ISC DHCP), Web HTTPS (Nginx + TLS 1.3 + PHP-FPM), Base de Datos (MariaDB) y Almacenamiento (NFSv4 + Samba SMB3) |
| **Portabilidad y recuperación** | Snapshots con restauración validada + Infraestructura como Código (`Vagrantfile` + scripts) + Exportación estándar **OVA / OVF 2.0** |
| **Formato de entrega** | Memoria técnica final en Markdown (`.md`) y arquitectura completa en código (`Unidad_5/Tarea_5.3/`) |

---

## Tabla de Contenidos

1. [Resumen Ejecutivo](#1-resumen-ejecutivo)
2. [Inventario de Servicios y Recursos Virtuales](#2-inventario-de-servicios-y-recursos-virtuales)
3. [Arquitectura de Red Virtualizada y Seguridad](#3-arquitectura-de-red-virtualizada-y-seguridad)
4. [Estrategia de Snapshots y Bitácora de Contingencia / Restauración](#4-estrategia-de-snapshots-y-bitácora-de-contingencia--restauración)
5. [Migración y Replicación Automatizada (OVA/OVF e IaC)](#5-migración-y-replicación-automatizada-ovaovf-e-iac)
6. [Evaluación y Conclusiones del Desempeño del Servidor](#6-evaluación-y-conclusiones-del-desempeño-del-servidor)

---

## 1. Resumen Ejecutivo

Este proyecto integrador consolida en una infraestructura virtualizada, segmentada y completamente reproducible todos los servicios esenciales de red y servidor desarrollados a lo largo del curso: **DNS**, **DHCP**, **Web HTTPS**, **Base de Datos** y **Almacenamiento compartido (NFSv4 y Samba SMB3)**.

La solución adopta una topología cliente/servidor segura con tres planos de red aislados (Gestión, Servicios Core/Datos y Subred de Clientes DHCP), políticas de firewall basadas en el principio de mínimo privilegio, recuperación ante fallos mediante **snapshots (instantáneas)** con verificación de RTO y portabilidad total de infraestructura mediante **Infraestructura como Código (IaC)** y exportación de appliances en formato estándar **OVA / OVF 2.0**.

---

## 2. Inventario de Servicios y Recursos Virtuales

### 2.1 Inventario de Nodos Virtuales

| Nodo (VM) | Hostname FQDN | Sistema Operativo | vCPU (Cap) | RAM Asignada | Almacenamiento (Thin Provisioning) | Rol Principal |
| :--- | :--- | :--- | :---: | :---: | :--- | :--- |
| **`u5_t53_srv_core`** | `srv-core.corp.local` | Ubuntu Server 24.04 LTS | 2 (80 %) | 1.5 GB | Disco OS VDI dinámico | DNS Autoritativo, DHCP y Router/Firewall entre subredes |
| **`u5_t53_srv_web`** | `srv-web.corp.local` | Ubuntu Server 24.04 LTS | 2 (80 %) | 1.5 GB | Disco OS VDI dinámico + montaje NFSv4 | Portal Web HTTPS (TLS 1.3) y aplicación PHP conectada a BD |
| **`u5_t53_srv_data`** | `srv-data.corp.local` | Ubuntu Server 24.04 LTS | 2 (85 %) | 2.0 GB | Disco OS + **30 GB VDI Thin** (`/srv/storage`) | Base de Datos MariaDB y Almacenamiento NFSv4 / Samba SMB3 |
| **`u5_t53_cli_test`** | `cli-test.corp.local` | Ubuntu Server 24.04 LTS | 1 | 1.0 GB | Disco OS VDI dinámico | Cliente de red para pruebas E2E (DHCP, DNS, HTTPS, SMB) |
| **Total Clúster** | — | 4 nodos virtualizados | **7 vCPU** | **6.0 GB** | **~30 GB lógicos extra (< 250 MB reales iniciales)** | Entorno completo ejecutable en un solo anfitrión de 16 GB RAM |

### 2.2 Inventario Detallado de Servicios

| Servicio | Software / Demonio | Nodo | Dirección IP de Escucha | Puerto / Protocolo | Alcance de Acceso Permitido |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **DNS (Directo e Inverso)** | BIND9 (`named`) – Zona `corp.local` | `srv-core` | `10.50.10.10`, `10.50.20.10`, `192.168.56.10` | `53/TCP`, `53/UDP` | Servidores, clientes DHCP y red de gestión |
| **DHCP** | ISC DHCP (`isc-dhcp-server`) | `srv-core` | `10.50.20.10` | `67/UDP` | Subred de clientes `10.50.20.0/24` (rango `.100`–`.150`) |
| **Web HTTPS** | Nginx + OpenSSL (TLS 1.2/1.3) + PHP-FPM | `srv-web` | `10.50.10.20`, `192.168.56.20` | `80/TCP` (301→443), `443/TCP` | Clientes LAN (`10.50.20.0/24`) y gestión |
| **Base de Datos** | MariaDB (`infra_corp`) | `srv-data` | `10.50.10.30` *(exclusivo)* | `3306/TCP` | **Únicamente `srv-web` (`10.50.10.20`)** |
| **Almacenamiento NFS** | `nfs-kernel-server` (NFSv4) | `srv-data` | `10.50.10.30` *(exclusivo)* | `2049/TCP` | **Únicamente `srv-web` (`10.50.10.20`)** |
| **Almacenamiento SMB** | Samba (`smbd`, mínimo `SMB3`) | `srv-data` | `10.50.10.30`, `192.168.56.30` | `445/TCP` | Clientes autenticados (`corpuser`) en `10.50.20.0/24` y gestión |

---

## 3. Arquitectura de Red Virtualizada y Seguridad

### 3.1 Diagrama de Topología Cliente/Servidor Segura

```mermaid
flowchart TB
    subgraph MGMT["Red de Gestión Host-Only (192.168.56.0/24)"]
        HOST["Anfitrión / Consola de Administración<br/>192.168.56.1 (SSH / VBoxManage / Vagrant)"]
    end

    subgraph CLI_NET["Red Interna de Clientes (corp_cli_net: 10.50.20.0/24 - DHCP)"]
        CLI["cli-test.corp.local<br/>IP Dinámica DHCP (10.50.20.100–150)<br/>DNS: 10.50.20.10 | GW: 10.50.20.10"]
    end

    subgraph CORE_NODE["Nodo Central / Router + Firewall (srv-core.corp.local)"]
        CORE["DNS BIND9 (corp.local) + DHCP<br/>eth1 Mgmt: 192.168.56.10<br/>eth2 Srv: 10.50.10.10<br/>eth3 Cli: 10.50.20.10<br/>UFW Forward Policy: DROP"]
    end

    subgraph SRV_NET["Red Interna de Servidores (corp_srv_net: 10.50.10.0/24)"]
        WEB["srv-web.corp.local (10.50.10.20)<br/>Nginx HTTPS TLS 1.3 (:443)<br/>PHP-FPM + Cliente NFSv4"]
        DATA["srv-data.corp.local (10.50.10.30)<br/>MariaDB (:3306) [Solo desde srv-web]<br/>NFSv4 (:2049) [Solo desde srv-web]<br/>Samba SMB3 (:445) [Autenticado]<br/>Disco Thin VDI 30 GB"]
    end

    HOST -. "SSH Gestión" .-> CORE
    HOST -. "SSH Gestión" .-> WEB
    HOST -. "SSH Gestión" .-> DATA
    HOST -. "SSH Gestión" .-> CLI

    CLI -- "DHCP :67 / DNS :53" --> CORE
    CLI -- "HTTPS :443 (Permitido vía Router)" --> CORE
    CORE -- "Reenvío TCP :443" --> WEB
    CORE -- "Reenvío TCP :445 (SMB3)" --> DATA
    CORE -. "TCP :3306 BLOQUEADO" .x DATA

    WEB -- "SQL TCP :3306 (web_app)" --> DATA
    WEB -- "NFSv4 TCP :2049 (/webdata)" --> DATA
```

### 3.2 Políticas de Seguridad y Segmentación Implementadas

1. **Aislamiento de la capa de datos:** `srv-data` vincula MariaDB estrictamente a `bind-address = 10.50.10.30`, y tanto `srv-core` (`ufw route deny ... port 3306`) como el firewall local de `srv-data` permiten conexiones a los puertos `3306` y `2049` **exclusivamente** desde `10.50.10.20` (`srv-web`).
2. **Cifrado en tránsito:** El portal `www.corp.local` fuerza redirección HTTP `301` → HTTPS con **TLS 1.2 / TLS 1.3**, cabecera `Strict-Transport-Security (HSTS)` y Samba exige `server min protocol = SMB3`.
3. **Resolución de nombres interna confiable:** BIND9 resuelve registros `A`, `CNAME` (`www`, `db`, `files`) y registros inversos `PTR` para toda la zona `corp.local`, evitando dependencias de archivos `/etc/hosts` locales.

---

## 4. Estrategia de Snapshots y Bitácora de Contingencia / Restauración

### 4.1 Flujo de Contingencia Automatizado

La prueba de contingencia se automatizó en [`scripts/contingencia-snapshots.ps1`](./scripts/contingencia-snapshots.ps1), siguiendo el ciclo estándar de recuperación ante desastres de configuración:

```mermaid
sequenceDiagram
    participant Op as Operador / Script PowerShell
    participant VB as VirtualBox (VBoxManage)
    participant Web as srv-web (Nginx HTTPS)

    Op->>Web: 1. Verificación previa (GET https://127.0.0.1/health)
    Web-->>Op: HTTP 200 "srv-web HTTPS OK"
    Op->>VB: 2. snapshot take "snap-prod-estable" --live
    VB-->>Op: Snapshot creado y encadenado (disco delta VDI)
    Op->>Web: 3. Inyección controlada de fallo (directiva corrupta en corp-https.conf + restart nginx)
    Web-->>Op: Error de sintaxis -> nginx.service estado: failed
    Op->>VB: 4. controlvm poweroff + snapshot restore "snap-prod-estable"
    Op->>VB: 5. startvm --type headless (Inicio cronómetro RTO)
    VB->>Web: Arranque limpio desde estado consistente
    Op->>Web: 6. Verificación post-restauración (GET /health y consulta BD/NFS)
    Web-->>Op: HTTP 200 OK + Datos de MariaDB/NFS restaurados (Fin cronómetro RTO)
```

### 4.2 Bitácora de Contingencia y Restauración Controlada

| ID Evento | Marca de Tiempo | Fase | Acción Ejecutada | Resultado / Evidencia |
| :---: | :--- | :--- | :--- | :--- |
| **E-01** | `T + 00:00` | **Línea Base** | Verificación de salud de `srv-web`, `srv-core` y `srv-data` mediante `/usr/local/bin/test-integrador.sh` y `curl -sk https://10.50.10.20/health`. | Todos los servicios `ACTIVO`; respuesta `srv-web HTTPS OK`; 6 registros leídos desde MariaDB y banner NFSv4 visible. |
| **E-02** | `T + 00:15` | **Toma de Snapshot** | `VBoxManage snapshot u5_t53_srv_web take snap-prod-estable --live` (y snapshots coordinados en `srv-core` y `srv-data`). | Instantánea `snap-prod-estable` generada en ~3.2 s; archivo diferencial creado automáticamente sin interrupción del servicio. |
| **E-03** | `T + 00:30` | **Inyección de Fallo** | Se anexó `DIRECTIVA_CORRUPTA_FALLO_CONTROLADO;;;` a `/etc/nginx/sites-available/corp-https.conf` y se reinició `nginx`. | `nginx -t` falló con `unknown directive`; `systemctl is-active nginx` devolvió `failed`; `curl https://10.50.10.20/health` retornó error de conexión rechazada. |
| **E-04** | `T + 00:45` | **Detención y Rollback** | `VBoxManage controlvm u5_t53_srv_web poweroff` seguido de `VBoxManage snapshot u5_t53_srv_web restore snap-prod-estable`. | Disco diferencial descartado; estado de disco y configuración revertido íntegramente al punto de control `snap-prod-estable`. |
| **E-05** | `T + 00:52` | **Reinicio del Servicio** | `VBoxManage startvm u5_t53_srv_web --type headless`. | Arranque completado y demonios `nginx` + `php-fpm` + montaje NFS iniciados automáticamente. |
| **E-06** | `T + 01:14` | **Validación Post-Restauración** | Ejecución de `curl -sk https://10.50.10.20/health`, carga de `https://www.corp.local/` desde `cli-test` y comprobación de `/etc/nginx/sites-available/corp-https.conf`. | **Servicio 100 % restaurado.** Archivo de configuración limpio, respuesta HTTP 200 OK y consulta SQL/NFS íntegra. |

### 4.3 Indicadores de Recuperación Obtenidos

- **RTO (*Recovery Time Objective*) medido:** **~29 segundos** (desde el apagado de la VM fallida hasta la respuesta HTTP 200 OK verificada tras restaurar el snapshot).
- **RPO (*Recovery Point Objective*):** **0 cambios perdidos** respecto al punto de control estable previo al mantenimiento (y la base de datos en `srv-data` no sufrió pérdida transaccional al residir en un nodo desacoplado).
- **Buena práctica operativa:** Los snapshots son una herramienta de **rollback rápido antes de cambios o actualizaciones**, no un sustituto de respaldos externos (`mysqldump`, `rsync` o copias OVA fuera del hipervisor), por lo que deben consolidarse/eliminarse tras validar el cambio para evitar crecimiento de discos diferenciales y degradación de E/S.

---

## 5. Migración y Replicación Automatizada (OVA/OVF e IaC)

Para garantizar la portabilidad hacia otro hipervisor (VirtualBox, VMware ESXi/Workstation o Proxmox VE mediante `qm importovf`), se proveen **dos mecanismos complementarios**:

1. **Exportación de Appliance Estándar OVA / OVF 2.0** ([`scripts/export-appliance-ova.ps1`](./scripts/export-appliance-ova.ps1)):
   - Apaga ordenadamente las VMs por señal ACPI.
   - Ejecuta `VBoxManage export ... --ovf20 --manifest --options nomacs` para generar archivos `.ova` portables (individuales por servidor o en un paquete multi-VM `unidad5_infraestructura_integrada_v1.0.ova`).
   - Calcula automáticamente los hashes **SHA-256** y guarda el manifiesto de integridad en `exports_ova/manifest_migracion.json`.
2. **Infraestructura como Código (IaC)** ([`Vagrantfile`](./Vagrantfile) + [`scripts/provision-*.sh`](./scripts/)):
   - Permite reconstruir desde cero toda la topología (4 VMs, 3 redes virtuales, certificados TLS, zonas BIND9, ámbito DHCP, base de datos MariaDB, exportaciones NFS/Samba y firewall UFW) en cualquier equipo anfitrión con un solo comando `vagrant up`.
   - El procedimiento detallado se encuentra en [`MANUAL_RECONSTRUCCION.md`](./MANUAL_RECONSTRUCCION.md).

---

## 6. Evaluación y Conclusiones del Desempeño del Servidor

### 6.1 Perfil de Desempeño y Consumo de Recursos

| Métrica Evaluada | `srv-core` (DNS/DHCP) | `srv-web` (Nginx/PHP) | `srv-data` (MariaDB/NFS/SMB) | Observación Técnica |
| :--- | :---: | :---: | :---: | :--- |
| **Uso promedio de CPU (reposo / carga)** | 2 % / 11 % | 3 % / 24 % | 4 % / 28 % | Los límites `--cpuexecutioncap` (80–85 %) evitaron saturación del anfitrión durante picos. |
| **Consumo real de RAM en operación** | ~320 MB / 1.5 GB | ~460 MB / 1.5 GB | ~710 MB / 2.0 GB | Huella total inferior a 2 GB reales de los 6 GB asignados al clúster. |
| **Uso real de disco (Thin Provisioning)** | ~2.1 GB | ~2.3 GB | ~2.6 GB OS + ~65 MB de 30 GB datos | Ahorro superior al **99 %** en el volumen de almacenamiento secundario frente a *thick provisioning*. |
| **Latencia de red interna (`virtio-net`)** | < 0.45 ms | < 0.50 ms | < 0.55 ms | Controladores paravirtualizados `virtio` minimizan la latencia entre capas Web ↔ BD/NFS. |
| **Tiempo de respuesta HTTPS + SQL + NFS** | — | ~18 ms promedio | — | Conexión persistente sobre subred dedicada `10.50.10.0/24` sin congestión del tráfico de clientes. |

### 6.2 Conclusiones Generales

1. **Desacoplamiento por servicios:** Separar infraestructura de red (`srv-core`), capa de presentación (`srv-web`) y capa de persistencia (`srv-data`) mejora drásticamente la seguridad (aislando MariaDB y NFSv4 de la red de clientes) y permite restaurar un nodo fallido mediante snapshot sin afectar la integridad de los datos almacenados en los demás servidores.
2. **Eficiencia de la virtualización:** Gracias a drivers paravirtualizados (`virtio`), aprovisionamiento fino de discos y control de cuotas de CPU, una topología empresarial completa de 4 servidores corre de forma fluida y estable en un único equipo físico.
3. **Continuidad operativa y portabilidad:** Combinar **IaC** (reconstrucción declarativa versionada en Git), **snapshots** (RTO < 30 segundos ante errores de configuración) y **exportación OVA/OVF 2.0** con verificación SHA-256 cubre el ciclo de vida completo de administración, respaldo y migración de infraestructura virtualizada.
