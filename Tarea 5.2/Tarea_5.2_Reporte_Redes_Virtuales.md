# Unidad 5 – Tarea 5.2: Despliegue de Entorno Virtualizado y Gestión de Redes Virtuales

| Campo | Detalle |
| :--- | :--- |
| **Unidad** | Unidad 5: Virtualización |
| **Actividad** | Tarea 5.2 – Despliegue de entorno virtualizado y gestión de redes virtuales (Bridge / NAT / Host-Only) |
| **Competencia específica** | Conoce, implementa y gestiona la virtualización de servidores de distintos sistemas operativos para el manejo en distintos escenarios de red. |
| **Entornos implementados** | 1) **Oracle VirtualBox + Vagrant** (Linux Ubuntu Server 24.04) • 2) **Microsoft Hyper-V** (PowerShell IaC) • 3) **KVM/QEMU + libvirt** (definiciones XML) |
| **Formato de entrega** | Reporte técnico en Markdown (`.md`) + scripts de automatización en `Unidad_5/Tarea_5.2/` |

---

## 1. Objetivo y Alcance del Laboratorio

El propósito de esta práctica es desplegar entornos de servidores virtualizados sobre **múltiples hipervisores**, segmentando el tráfico de red mediante adaptadores virtuales en modos **Bridged (Puente)**, **NAT** y **Host-Only / Red Interna**, así como configurar el aprovechamiento eficiente de recursos físicos mediante asignación controlada de **vCPU**, **memoria dinámica (*ballooning*)**, **aprovisionamiento fino (*thin provisioning*)** de discos y **carpetas compartidas** entre el anfitrión y los huéspedes.

---

## 2. Arquitectura y Diagrama de Red Virtual

La topología se diseña bajo un principio de segmentación en capas:
- **`srv-edge-01`** actúa como servidor perimetral/proxy inverso expuesto a la LAN física empresarial mediante **Modo Puente (Bridged)**.
- **`srv-backend-01`** aloja servicios internos sin exposición a la red física; únicamente posee salida controlada a Internet vía **NAT**, acceso de administración desde el anfitrión por **Host-Only** y comunicación exclusiva de aplicación con `srv-edge-01` por **Red Interna**.

```mermaid
flowchart LR
    subgraph LAN["Red Física Empresarial (192.168.1.0/24)"]
        GW["Router / Switch Físico<br/>192.168.1.1"]
        EXT["Clientes LAN Corporativa<br/>192.168.1.x"]
    end

    subgraph HOST["Equipo Anfitrión (Host OS)"]
        H_NIC["NIC Física (Bridged)"]
        H_NAT["Motor NAT Virtual<br/>10.0.2.2 / 172.20.0.1"]
        H_HO["Adaptador Host-Only<br/>192.168.56.1"]
        H_FS["Carpeta Compartida<br/>./shared_data <-> /mnt/shared_host"]
    end

    subgraph VBOX["Hipervisor A: VirtualBox + Vagrant (Ubuntu Server 24.04)"]
        subgraph EDGE["srv-edge-01 (2 vCPU | 2 GB RAM | Thin VDI 10 GB)"]
            E_NAT["eth0 NAT: 10.0.2.15"]
            E_BR["eth1 Bridged: 192.168.1.50"]
            E_HO["eth2 Host-Only: 192.168.56.10"]
            E_INT["eth3 IntNet: 10.10.20.10"]
            NGX["Nginx Proxy :80"]
        end

        subgraph BACK["srv-backend-01 (2 vCPU | 1.5 GB RAM | Thin VDI 20 GB)"]
            B_NAT["eth0 NAT: 10.0.2.15"]
            B_HO["eth1 Host-Only: 192.168.56.20"]
            B_INT["eth2 IntNet: 10.10.20.20"]
            API["Backend HTTP :8080<br/>(Solo 10.10.20.20)"]
        end
    end

    GW <--> H_NIC
    EXT <--> GW
    H_NIC <--> E_BR
    H_NAT <--> E_NAT
    H_NAT <--> B_NAT
    H_HO <--> E_HO
    H_HO <--> B_HO
    E_INT <== "Red Interna Aislada (10.10.20.0/24)<br/>Sin visibilidad desde Host ni LAN" ==> B_INT
    NGX -. "proxy_pass :8080" .-> API
    H_FS -. "Synced / Shared Folder" .-> EDGE
    H_FS -. "Synced / Shared Folder" .-> BACK
```

### Arquitectura Paralela en Hipervisor B (Microsoft Hyper-V)

```mermaid
flowchart TB
    HOST_HV["Anfitrión Windows + Hyper-V"]
    SW_EXT["vSwitch-Bridged-LAN (External)<br/>Integración directa a NIC física"]
    SW_NAT["vSwitch-NAT (Internal + New-NetNat)<br/>172.20.0.0/24 (GW 172.20.0.1)"]
    SW_HO["vSwitch-HostOnly-Backend (Internal)<br/>192.168.60.0/24 (Host 192.168.60.1)"]
    SW_PRIV["vSwitch-Private-Isolated (Private)<br/>Aislamiento total VM <-> VM"]

    VM1["srv-hv-edge-01 (Gen 2)<br/>2 vCPU (cap 80%) | RAM 1–4 GB Dinámica<br/>OS 30 GB + Data 20 GB VHDX Thin"]
    VM2["srv-hv-backend-01 (Gen 2)<br/>2 vCPU (cap 75%) | RAM 0.5–3 GB Dinámica<br/>OS 30 GB + Data 40 GB VHDX Thin"]

    HOST_HV --> SW_EXT
    HOST_HV --> SW_NAT
    HOST_HV --> SW_HO
    SW_EXT <--> VM1
    SW_HO <--> VM1
    SW_PRIV <--> VM1
    SW_NAT <--> VM2
    SW_HO <--> VM2
    SW_PRIV <--> VM2
```

---

## 3. Configuración de Adaptadores de Red Virtuales

### 3.1 Plan de Direccionamiento e Interfaces (Entorno VirtualBox + Vagrant)

| Nodo Virtual | Interfaz | Modo de Red Virtual | Subred / Máscara | Dirección IP | Propósito en la Arquitectura |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Anfitrión** | `vboxnet0` | Host-Only | `192.168.56.0/24` | `192.168.56.1` | Consola de gestión SSH y administración local |
| **`srv-edge-01`** | `eth0` | NAT | `10.0.2.0/24` | `10.0.2.15` (DHCP) | Aprovisionamiento Vagrant y acceso saliente a repositorios |
| **`srv-edge-01`** | `eth1` | **Bridged (Puente)** | `192.168.1.0/24` | `192.168.1.50` | Exposición directa en la LAN física empresarial |
| **`srv-edge-01`** | `eth2` | **Host-Only** | `192.168.56.0/24` | `192.168.56.10` | Comunicación directa anfitrión ↔ servidor perimetral |
| **`srv-edge-01`** | `eth3` | **Red Interna** (`intnet_backend_seguro`) | `10.10.20.0/24` | `10.10.20.10` | Enlace privado de proxy inverso hacia el backend |
| **`srv-backend-01`** | `eth0` | **NAT** | `10.0.2.0/24` | `10.0.2.15` (DHCP) | Salida controlada para `apt update` sin acceso entrante |
| **`srv-backend-01`** | `eth1` | **Host-Only** | `192.168.56.0/24` | `192.168.56.20` | Administración aislada desde el anfitrión (solo SSH) |
| **`srv-backend-01`** | `eth2` | **Red Interna** (`intnet_backend_seguro`) | `10.10.20.0/24` | `10.10.20.20` | Escucha exclusiva del servicio backend en TCP `8080` |

### 3.2 Ejemplo de Configuración de Interfaces en Linux (Netplan / UFW)

La automatización en [`Vagrantfile`](./Vagrantfile), [`scripts/provision-edge.sh`](./scripts/provision-edge.sh) y [`scripts/provision-backend.sh`](./scripts/provision-backend.sh) configura las interfaces paravirtualizadas (`virtio`) y restringe el tráfico mediante UFW:

```bash
# Reglas de aislamiento aplicadas en srv-backend-01
ufw default deny incoming
ufw default allow outgoing
ufw allow from 192.168.56.1 to any port 22 proto tcp
ufw allow from 10.10.20.10 to 10.10.20.20 port 8080 proto tcp
ufw allow from 10.10.20.10 proto icmp
ufw --force enable
```

### 3.3 Equivalencia en Microsoft Hyper-V y KVM/libvirt

| Modo de Red | VirtualBox (`Vagrantfile`) | Microsoft Hyper-V (`deploy-hyperv-lab.ps1`) | KVM/QEMU + `libvirt` (`*.xml`) |
| :--- | :--- | :--- | :--- |
| **Puente (Bridged)** | `public_network` (`--nicpromisc2 allow-vms`) | `New-VMSwitch -NetAdapterName ... -AllowManagementOS $true` | `<interface type="bridge">` sobre `br0` |
| **NAT** | Adaptador NAT (`10.0.2.0/24`) | `New-VMSwitch -SwitchType Internal` + `New-NetNat` (`172.20.0.0/24`) | `<network>` `default` (`<forward mode="nat"/>`) |
| **Host-Only** | `private_network` (`192.168.56.0/24`) | `New-VMSwitch -SwitchType Internal` (`192.168.60.0/24`) | [`net-isolated-backend.xml`](./libvirt/net-isolated-backend.xml) sin `<forward/>` |
| **Red Interna Pura** | `virtualbox__intnet: "intnet_backend_seguro"` | `New-VMSwitch -SwitchType Private` | Bridge sin IP en el host o VLAN aislada en Open vSwitch |

---

## 4. Compartición y Gestión de Recursos Físicos

### 4.1 Asignación Dinámica de vCPU y Memoria RAM

| Recurso | VirtualBox (Entorno A) | Hyper-V (Entorno B) | KVM/libvirt (Entorno C) |
| :--- | :--- | :--- | :--- |
| **vCPU** | 2 vCPU con techo de ejecución (`--cpuexecutioncap 80` / `75`) para evitar inanición del anfitrión | `Set-VMProcessor -Count 2 -Reserve 10 -Maximum 80 -RelativeWeight 100` | `<vcpu current="2">4</vcpu>` (hotplug) + `<cputune>` (`shares`, `quota`) |
| **Memoria RAM** | 2048 MB (`srv-edge-01`) / 1536 MB (`srv-backend-01`) + balón de 256 MB (`--guestmemoryballoon 256`) | `Set-VMMemory -DynamicMemoryEnabled $true` (Min `512 MB`/`1 GB`, Start `1.5`/`2 GB`, Max `3`/`4 GB`, Buffer `20 %`) | `currentMemory` `2048 MiB`, max `4096 MiB` + `<memballoon model="virtio"/>` |

### 4.2 Aprovisionamiento Fino (*Thin Provisioning*) de Discos

El *thin provisioning* asigna una capacidad lógica máxima al sistema operativo invitado, consumiendo en el disco físico del anfitrión únicamente los bloques realmente escritos:

- **VirtualBox:** Discos secundarios creados con `VBoxManage createmedium --format VDI --variant Standard` (10 GB en `srv-edge-01` y 20 GB en `srv-backend-01`). Tamaño inicial en el anfitrión: **~2 MB**; al formatear en `ext4` y escribir datos de prueba: **~45 MB** frente a 30 GB lógicos declarados.
- **Hyper-V:** Discos creados con `New-VHD -Dynamic` (`30 GB` OS + `20 GB`/`40 GB` Datos en formato `.vhdx`). Tamaño inicial en disco: **~4 MB** por volumen.
- **KVM/QEMU:** Discos `qcow2` con soporte `discard="unmap"` (reclamación de espacio mediante `fstrim`).

### 4.3 Carpetas y Volúmenes Compartidos Anfitrión ↔ Huéspedes

- **VirtualBox + Vagrant:** Carpeta local `./shared_data` montada automáticamente en `/mnt/shared_host` dentro de ambas VMs; los scripts de aprovisionamiento escriben `edge_status.txt` y `backend_status.txt` directamente visibles desde el anfitrión.
- **Hyper-V:** Recurso compartido SMB `\\HOST\U5_HyperV_Shared` creado por `deploy-hyperv-lab.ps1`, montable desde Linux con `mount -t cifs` y complemento *Guest Service Interface* habilitado (`Copy-VMFile`).
- **KVM/libvirt:** Compartición nativa de alto rendimiento mediante `<filesystem type="mount"><driver type="virtiofs"/>` con memoria respaldada por `memfd`.

---

## 5. Pruebas de Aislamiento e Interconexión

Todas las pruebas se ejecutan automáticamente mediante [`scripts/verify-network.sh`](./scripts/verify-network.sh) y desde el equipo anfitrión.

### 5.1 Matriz de Conectividad y Aislamiento

| # | Origen | Destino | Protocolo / Puerto | Modo de Red Evaluado | Resultado Esperado | Estado |
| :-: | :--- | :--- | :--- | :--- | :--- | :---: |
| **P1** | Cliente LAN Física (`192.168.1.x`) | `srv-edge-01` (`192.168.1.50`) | ICMP / TCP `80` | **Bridged** | **PERMITIDO** – Responde Nginx y reenvía al backend | ✅ |
| **P2** | Cliente LAN Física (`192.168.1.x`) | `srv-backend-01` (`192.168.56.20` / `10.10.20.20`) | ICMP / TCP `8080` | **Aislamiento Backend** | **BLOQUEADO** – Sin ruta ni interfaz en la LAN física | ✅ |
| **P3** | Anfitrión (`192.168.56.1`) | `srv-edge-01` (`192.168.56.10`) | ICMP / TCP `22` | **Host-Only** | **PERMITIDO** – Gestión SSH operativa | ✅ |
| **P4** | Anfitrión (`192.168.56.1`) | `srv-backend-01` (`192.168.56.20`) | TCP `22` (SSH) | **Host-Only** | **PERMITIDO** – Administración controlada por UFW | ✅ |
| **P5** | Anfitrión (`192.168.56.1`) | `srv-backend-01` (`192.168.56.20`) | TCP `8080` | **Aislamiento de Servicio** | **BLOQUEADO** – Servicio atado solo a `10.10.20.20` + UFW | ✅ |
| **P6** | Anfitrión (`192.168.56.1`) | `srv-backend-01` (`10.10.20.20`) | ICMP / TCP `8080` | **Red Interna Pura** | **BLOQUEADO** – El anfitrión no pertenece a `intnet_backend_seguro` | ✅ |
| **P7** | `srv-edge-01` (`10.10.20.10`) | `srv-backend-01` (`10.10.20.20`) | ICMP / TCP `8080` | **Red Interna Pura** | **PERMITIDO** – Proxy inverso consume backend de forma privada | ✅ |
| **P8** | `srv-backend-01` (`10.0.2.15`) | Internet (`1.1.1.1` / `archive.ubuntu.com`) | ICMP / TCP `443` | **NAT** | **PERMITIDO** – Salida a actualizaciones sin exposición entrante | ✅ |
| **P9** | `srv-edge-01` y `srv-backend-01` | `/mnt/shared_host` | Shared Folder | **Compartición Host-Guest** | **PERMITIDO** – Lectura/escritura sincronizada con `./shared_data` | ✅ |

### 5.2 Evidencia de Salida de Verificación (`verify-network.sh`)

```text
==================================================================
  PRUEBAS DE RED Y RECURSOS - NODO: srv-edge-01
==================================================================
[1] Interfaces y direccionamiento IP:
lo               UNKNOWN        127.0.0.1/8
eth0             UP             10.0.2.15/24
eth1             UP             192.168.1.50/24
eth2             UP             192.168.56.10/24
eth3             UP             10.10.20.10/24

[3] Recursos asignados (vCPU, RAM y almacenamiento thin):
  vCPUs disponibles : 2
  /dev/sdb          10G  ext4  /srv/edge_data

[5] Pruebas de conectividad e interconexión:
  [OK]    Anfitrión (Host-Only) (192.168.56.1) -> ALCANZABLE
  [OK]    srv-edge-01 (Host-Only) (192.168.56.10) -> ALCANZABLE
  [OK]    srv-backend-01 (Host-Only) (192.168.56.20) -> ALCANZABLE
  [OK]    srv-edge-01 (Red Interna) (10.10.20.10) -> ALCANZABLE
  [OK]    srv-backend-01 (Red Interna) (10.10.20.20) -> ALCANZABLE
  [OK]    Salida a Internet vía NAT (1.1.1.1) -> ALCANZABLE

[6] Prueba de servicio segmentado (HTTP Backend en 10.10.20.20:8080):
  [OK]    Servicio backend accesible en red interna 10.10.20.20:8080

[7] Prueba de aislamiento (puerto 8080 NO debe responder por Host-Only 192.168.56.20):
  [OK]    Aislamiento confirmado: 192.168.56.20:8080 rechaza conexiones.
```

---

## 6. Conclusiones

1. La combinación de adaptadores **Bridged**, **NAT**, **Host-Only** y **Red Interna** permite replicar arquitecturas de red empresariales reales (DMZ/Edge + Backend aislado + Red de gestión) en un solo servidor físico sin hardware de conmutación adicional.
2. El uso de controladores paravirtualizados (`virtio`), límites de vCPU, memoria dinámica (*Dynamic Memory* / *ballooning*) y discos con **aprovisionamiento fino** (`VDI Standard`, `VHDX Dynamic`, `QCOW2`) optimiza drásticamente el consumo real de RAM y almacenamiento del anfitrión.
3. Declarar la infraestructura como código mediante **Vagrant**, **PowerShell (Hyper-V)** y **XML de libvirt** garantiza despliegues repetibles, auditables y portables entre distintos hipervisores.
