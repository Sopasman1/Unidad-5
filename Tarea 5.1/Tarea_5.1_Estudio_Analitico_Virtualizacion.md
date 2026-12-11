# Unidad 5 – Tarea 5.1: Estudio Analítico de Arquitecturas de Virtualización e Hipervisores

| Campo | Detalle |
| :--- | :--- |
| **Unidad** | Unidad 5: Virtualización |
| **Actividad** | Tarea 5.1 – Estudio analítico de arquitecturas de virtualización e hipervisores |
| **Competencia específica** | Conoce, implementa y gestiona la virtualización de servidores de distintos sistemas operativos para el manejo en distintos escenarios de red. |
| **Formato de entrega** | Documento técnico en Markdown (`.md`) y documentación en repositorio GitHub (`Unidad_5/Tarea_5.1/`) |
| **Fecha** | 2026 |

---

## Tabla de Contenidos

1. [Marco Analítico y Principios de la Virtualización](#1-marco-analítico-y-principios-de-la-virtualización)
2. [Clasificación y Arquitecturas de Virtualización](#2-clasificación-y-arquitecturas-de-virtualización)
   - [2.1 Hipervisores Tipo 1 (Bare-Metal)](#21-hipervisores-tipo-1-bare-metal)
   - [2.2 Hipervisores Tipo 2 (Hosted) y Arquitectura Híbrida KVM/QEMU](#22-hipervisores-tipo-2-hosted-y-arquitectura-híbrida-kvmqemu)
   - [2.3 Contenedores de Sistema Operativo](#23-contenedores-de-sistema-operativo)
3. [Tabla Comparativa Técnica](#3-tabla-comparativa-técnica)
   - [3.1 Comparativa por Categoría Arquitectónica](#31-comparativa-por-categoría-arquitectónica)
   - [3.2 Matriz Técnica por Plataforma](#32-matriz-técnica-por-plataforma)
4. [Criterios de Selección por Escenario de Red](#4-criterios-de-selección-por-escenario-de-red)
5. [Conclusiones](#5-conclusiones)
6. [Referencias Técnicas](#6-referencias-técnicas)

---

## 1. Marco Analítico y Principios de la Virtualización

La **virtualización** es la técnica mediante la cual se crea una capa de abstracción de software sobre los recursos físicos de cómputo (procesador, memoria RAM, almacenamiento y tarjetas de red) para presentar múltiples entornos de ejecución aislados e independientes sobre un mismo servidor físico (*host*). El componente encargado de gestionar esta abstracción, arbitrar el acceso al hardware y garantizar el aislamiento entre los entornos invitados (*guests*) recibe el nombre de **Monitor de Máquina Virtual (VMM)** o **Hipervisor**.

### 1.1 Fundamentos Teóricos: Teorema de Popek y Goldberg

En 1974, Gerald J. Popek y Robert P. Goldberg formalizaron las tres propiedades esenciales que debe cumplir un Monitor de Máquina Virtual:

1. **Equivalencia (Fidelidad):** Un programa que se ejecuta bajo control del hipervisor debe mostrar un comportamiento esencialmente idéntico al que tendría ejecutándose directamente sobre el hardware real, salvo diferencias de temporización o disponibilidad de recursos.
2. **Control de recursos (Seguridad/Aislamiento):** El hipervisor conserva el control total sobre los recursos físicos virtualizados; ninguna máquina virtual puede acceder directamente al hardware o a la memoria de otra sin autorización explícita.
3. **Eficiencia:** Una fracción estadísticamente dominante de las instrucciones de la máquina virtual debe ejecutarse directamente en la CPU física sin intervención constante del hipervisor.

### 1.2 Técnicas de Virtualización de CPU, Memoria y E/S

En arquitecturas `x86/x86_64`, el sistema operativo tradicional se ejecuta en el anillo de privilegios más alto (**Ring 0**) y las aplicaciones de usuario en **Ring 3**. Para virtualizar múltiples sistemas operativos sin conflictos en Ring 0, existen cuatro enfoques principales:

- **Traducción Binaria (*Full Virtualization* por software):** El sistema operativo invitado se ejecuta en Ring 1 y el hipervisor en Ring 0. Las instrucciones privilegiadas y sensibles se interceptan y traducen dinámicamente en tiempo de ejecución. No requiere modificar el *guest OS*, pero introduce penalización de CPU.
- **Paravirtualización:** El núcleo del sistema operativo invitado se modifica (o incorpora controladores paravirtualizados como `virtio`, `vmxnet3` o *Hyper-V Integration Services*) para comunicarse directamente con el hipervisor mediante *hypercalls*, evitando la costosa emulación de hardware heredado.
- **Virtualización Asistida por Hardware (HVM):** Extensiones de CPU como **Intel VT-x** y **AMD-V** introducen un modo de ejecución adicional (*VMX root* para el hipervisor y *VMX non-root* para el invitado), permitiendo que el sistema operativo invitado ejecute su kernel en Ring 0 virtualizado mientras las operaciones sensibles generan un *VM-Exit* controlado hacia el hipervisor.
- **Asistencia de Memoria y E/S:**
  - **SLAT (*Second Level Address Translation*):** **Intel EPT** y **AMD RVI/NPT** traducen direcciones físicas del invitado a direcciones físicas del anfitrión directamente por hardware, reduciendo drásticamente el *overhead* de las *shadow page tables*.
  - **IOMMU (*Intel VT-d / AMD-Vi*):** Permite asignar dispositivos PCIe físicos directamente a una VM (*PCI Passthrough*) de forma segura mediante remapeo de DMA.
  - **SR-IOV (*Single Root I/O Virtualization*):** Permite que una sola NIC física se presente como múltiples funciones virtuales (*Virtual Functions, VF*) asignables directamente a distintas VMs con latencia casi nativa.

---

## 2. Clasificación y Arquitecturas de Virtualización

### 2.1 Hipervisores Tipo 1 (Bare-Metal)

Un **Hipervisor Tipo 1** se instala directamente sobre el hardware físico del servidor, sin un sistema operativo anfitrión de propósito general de por medio. El hipervisor actúa como un núcleo especializado de planificación de CPU, gestión de memoria y acceso a E/S, minimizando la superficie de ataque y la sobrecarga de recursos.

#### Diagrama de Arquitectura: Hipervisor Tipo 1 (Bare-Metal)

```mermaid
flowchart TB
    subgraph VM1["Máquina Virtual 1 (Linux Server)"]
        A1["Aplicaciones / Servicios"]
        OS1["Guest OS + Drivers Paravirtualizados"]
        A1 --> OS1
    end

    subgraph VM2["Máquina Virtual 2 (Windows Server)"]
        A2["Aplicaciones / Servicios"]
        OS2["Guest OS + Drivers Paravirtualizados"]
        A2 --> OS2
    end

    subgraph VM3["Máquina Virtual 3 (BSD / Router)"]
        A3["Servicios de Red"]
        OS3["Guest OS"]
        A3 --> OS3
    end

    HYP["Hipervisor Tipo 1 Bare-Metal<br/>(VMware ESXi / Proxmox VE / Hyper-V Server)"]
    HW["Hardware Físico del Servidor<br/>(CPU VT-x/AMD-V • RAM ECC • NICs • Storage SAN/NVMe)"]

    OS1 --> HYP
    OS2 --> HYP
    OS3 --> HYP
    HYP --> HW
```

#### Análisis de Plataformas Representativas

1. **Proxmox VE (Virtual Environment):**
   - **Arquitectura:** Plataforma de código abierto basada en Debian Linux con kernel optimizado que integra **KVM** (para máquinas virtuales completas) y **LXC** (para contenedores de sistema) bajo una única consola web y API REST.
   - **Gestión y alta disponibilidad:** Soporta clústeres nativos mediante Corosync, migración en vivo (*Live Migration*), almacenamiento hiperconvergente con **Ceph**, **ZFS** nativo (snapshots instantáneos, compresión y replicación) y respaldo incremental deduplicado con Proxmox Backup Server (PBS).
   - **Fortalezas:** Sin costo de licenciamiento base, soporte nativo para KVM + LXC + ZFS + Ceph, ideal para PyMEs, laboratorios universitarios y centros de datos que buscan independencia de proveedor.

2. **VMware ESXi:**
   - **Arquitectura:** Hipervisor propietario basado en el microkernel **VMkernel** (huella mínima de almacenamiento y memoria). Se administra individualmente vía Host Client o de forma centralizada mediante **vCenter Server** dentro del ecosistema vSphere.
   - **Gestión y alta disponibilidad:** Ofrece **vMotion** (migración en vivo sin interrupción), **Storage vMotion**, **DRS** (*Distributed Resource Scheduler*), **vSphere HA**, **Fault Tolerance**, **VMFS** (sistema de archivos en clúster) y **vSAN**.
   - **Fortalezas:** Estándar histórico en centros de datos corporativos por su madurez, ecosistema de respaldo/monitoreo y optimizaciones avanzadas de memoria (TPS, ballooning, compresión y swap en caché) y red (`vSphere Distributed Switch`).

3. **Microsoft Hyper-V Server:**
   - **Arquitectura:** Hipervisor de tipo **microkernel**. El hipervisor reside directamente sobre el hardware en Ring -1; crea una **Partición Padre** (*Root Partition*, que ejecuta el stack de administración de Windows Server y los proveedores de servicios de virtualización VSP) y múltiples **Particiones Hijas** (*Child Partitions*) que se comunican mediante un canal de memoria compartida de alta velocidad llamado **VMBus**.
   - **Gestión y alta disponibilidad:** Integración nativa con **PowerShell**, **Windows Admin Center**, **System Center Virtual Machine Manager (SCVMM)**, *Failover Clustering*, *Cluster Shared Volumes (CSV)*, *Storage Spaces Direct (S2D)* y *Live Migration* sin almacenamiento compartido.
   - **Fortalezas:** Excelente rendimiento en cargas de trabajo Windows Server y Linux (drivers LIS integrados en el kernel Linux), gestión automatizada mediante PowerShell y modelo de licenciamiento conveniente en entornos Microsoft.

---

### 2.2 Hipervisores Tipo 2 (Hosted) y Arquitectura Híbrida KVM/QEMU

Un **Hipervisor Tipo 2** se ejecuta como una aplicación sobre un sistema operativo anfitrión convencional (Windows, Linux o macOS). El hipervisor delega en el sistema operativo anfitrión gran parte de la planificación de hardware, gestión de energía y controladores de dispositivos físicos.

#### Diagrama de Arquitectura: Hipervisor Tipo 2 (Hosted)

```mermaid
flowchart TB
    subgraph VM1["Máquina Virtual 1"]
        A1["Aplicaciones"]
        G1["Guest OS"]
        A1 --> G1
    end

    subgraph VM2["Máquina Virtual 2"]
        A2["Aplicaciones"]
        G2["Guest OS"]
        A2 --> G2
    end

    subgraph APPS["Aplicaciones del Anfitrión"]
        APP["IDE / Navegador / Herramientas"]
    end

    HYP2["Hipervisor Tipo 2 Hosted<br/>(VirtualBox / VMware Workstation / QEMU)"]
    HOST["Sistema Operativo Anfitrión (Windows / Linux / macOS)"]
    HW["Hardware Físico<br/>(CPU • RAM • Disco • NIC)"]

    G1 --> HYP2
    G2 --> HYP2
    HYP2 --> HOST
    APP --> HOST
    HOST --> HW
```

#### Precisión Técnica sobre la Arquitectura Híbrida KVM/QEMU

Aunque suele agruparse junto a soluciones instalables sobre un SO Linux, **KVM (Kernel-based Virtual Machine)** posee una **arquitectura híbrida**: al cargarse como módulo del kernel (`kvm.ko`, `kvm-intel.ko` / `kvm-amd.ko`), transforma directamente al núcleo Linux en un hipervisor con comportamiento y rendimiento equivalente a **Tipo 1** (planificación directa vía CFS, memoria directa por el kernel, interrupciones y VT-x/AMD-V), mientras que **QEMU** opera en espacio de usuario (*userspace*) para emular dispositivos (chipset, discos, NICs `virtio`) y **libvirt** provee la API y gestión XML. Sin KVM (emulación pura), QEMU funciona como emulador/hipervisor Tipo 2 puro.

```mermaid
flowchart TB
    subgraph US["Espacio de Usuario (Userspace)"]
        LIB["libvirtd / virt-manager / virsh"]
        Q1["Proceso QEMU (VM 1)<br/>Emulación E/S + virtio"]
        Q2["Proceso QEMU (VM 2)<br/>Emulación E/S + virtio"]
        LIB -. "Gestión API / XML" .-> Q1
        LIB -. "Gestión API / XML" .-> Q2
    end

    subgraph KS["Espacio de Kernel (Linux Kernel)"]
        KVM["Módulo KVM (kvm-intel / kvm-amd)<br/>Planificación vCPU y VT-x/AMD-V"]
        VHOST["vhost-net / Linux Bridge / OVS / Storage"]
    end

    HW["Hardware Físico del Servidor"]

    Q1 -- "ioctl(/dev/kvm)" --> KVM
    Q2 -- "ioctl(/dev/kvm)" --> KVM
    Q1 --> VHOST
    Q2 --> VHOST
    KVM --> HW
    VHOST --> HW
```

#### Análisis de Plataformas Representativas

1. **Oracle VirtualBox:**
   - **Arquitectura:** Hipervisor Tipo 2 multiplataforma (Windows, Linux, macOS) de código abierto (GPLv3, con *Extension Pack* propietario para USB 3.0, RDP y cifrado). Utiliza módulos de kernel (`vboxdrv`, `vboxnetflt`, `vboxnetadp`) para acelerar la ejecución con VT-x/AMD-V y conmutar tráfico de red.
   - **Capacidades:** Soporta formatos VDI, VMDK, VHD y exportación/importación estándar **OVA/OVF**, snapshots encadenados, automatización CLI vía `VBoxManage` e integración directa con **Vagrant**.
   - **Casos de uso:** Desarrollo local, laboratorios académicos, pruebas multiplataforma y entornos reproducibles en estaciones de trabajo.

2. **VMware Workstation Pro / Player:**
   - **Arquitectura:** Hipervisor Tipo 2 de alto rendimiento para Windows y Linux, compartiendo gran parte del motor de virtualización de escritorio y controladores con el ecosistema VMware.
   - **Capacidades:** Editor avanzado de redes virtuales (`vmnet0`–`vmnet19`), clonación enlazada (*Linked Clones*), snapshots en árbol, soporte de virtualización anidada (*Nested Virtualization*), vTPM y migración directa de VMs hacia servidores ESXi.
   - **Casos de uso:** Laboratorios avanzados de redes, pruebas de seguridad, maquetas previas a producción en vSphere y virtualización anidada.

3. **KVM/QEMU (con libvirt):**
   - **Arquitectura:** Combinación estándar en entornos Linux (tanto en estaciones de trabajo con `virt-manager` como en nubes públicas/privadas como OpenStack y Proxmox).
   - **Capacidades:** Discos `qcow2` con *thin provisioning* y snapshots externos/internos, controladores `virtio` (disco, red, balón de memoria, `virtiofs`), definición declarativa de máquinas y redes virtuales en XML (`libvirt`) y rendimiento cercano al 98 % del metal desnudo.

---

### 2.3 Contenedores de Sistema Operativo

La **virtualización a nivel de sistema operativo** (contenedores) prescinde de virtualizar el hardware y de ejecutar un kernel completo por cada instancia. En su lugar, todos los contenedores **comparten el mismo núcleo del sistema operativo anfitrión**, logrando aislamiento lógico de procesos, red, usuarios y sistema de archivos mediante primitivas nativas del kernel Linux.

#### Diagrama de Arquitectura: Contenedores de Sistema Operativo

```mermaid
flowchart TB
    subgraph C1["Contenedor 1 (Nginx HTTPS)"]
        CA1["Binario Nginx + Config"]
        CL1["Librerías / Dependencias"]
        CA1 --> CL1
    end

    subgraph C2["Contenedor 2 (API / App)"]
        CA2["Aplicación"]
        CL2["Runtime + Librerías"]
        CA2 --> CL2
    end

    subgraph C3["Contenedor 3 (Base de Datos)"]
        CA3["MariaDB / PostgreSQL"]
        CL3["Librerías"]
        CA3 --> CL3
    end

    ENG["Motor de Contenedores<br/>(containerd / Docker / Podman / LXC-LXD)"]
    KERN["Kernel del SO Anfitrión<br/>(Namespaces • cgroups v2 • OverlayFS • seccomp/AppArmor)"]
    HW["Hardware Físico (o VM en la Nube)"]

    CL1 --> ENG
    CL2 --> ENG
    CL3 --> ENG
    ENG --> KERN
    KERN --> HW
```

#### Mecanismos Técnicos Clave

- **Namespaces (Aislamiento de visibilidad):** Separan lo que cada contenedor puede ver (`PID` para procesos, `NET` para interfaces/tablas de ruteo, `MNT` para puntos de montaje, `IPC` para memoria compartida, `UTS` para hostname, `USER` para mapeo de UIDs/GIDs sin privilegios).
- **Control Groups (`cgroups v2`):** Limitan, priorizan y contabilizan el uso de CPU, memoria RAM, ancho de banda de disco (IOPS) y número de procesos por contenedor.
- **Sistemas de archivos en capas (*OverlayFS* / ZFS / Btrfs):** Permiten compartir capas de solo lectura de una imagen base entre decenas de contenedores, escribiendo únicamente los deltas (*Copy-on-Write*), lo que reduce espacio en disco y acelera el arranque a milisegundos.
- **Contenedores de Sistema vs. Contenedores de Aplicación:**
  - **LXC / LXD (Incus):** Ejecutan un sistema init completo (`systemd`) comportándose de manera muy similar a una VM Linux ultraligera.
  - **Docker / containerd / Podman:** Orientados a empaquetar un microservicio o proceso principal con imágenes inmutables (estándar OCI) y orquestación (Kubernetes).
- **Limitación principal:** El aislamiento depende del kernel compartido; los contenedores Linux solo ejecutan cargas compatibles con el kernel Linux del host (para Windows sobre Linux o viceversa se requiere una capa VM subyacente) y una vulnerabilidad en el kernel puede comprometer a otros contenedores si no se refuerza con `user namespaces`, `seccomp`, *rootless containers* o *microVMs* (Kata Containers / Firecracker).

---

## 3. Tabla Comparativa Técnica

### 3.1 Comparativa por Categoría Arquitectónica

| Criterio de Evaluación | Hipervisores Tipo 1 (Bare-Metal) | Hipervisores Tipo 2 (Hosted) | Contenedores de SO (LXC / OCI) |
| :--- | :--- | :--- | :--- |
| **Sobrecarga de Hardware (*Overhead*)** | **Muy baja (2 % – 5 %):** Acceso directo a CPU (VT-x/AMD-V), memoria (EPT/NPT) y E/S mediante drivers paravirtualizados o SR-IOV. Sin SO anfitrión pesado consumiendo recursos. | **Media – Alta (10 % – 25 %):** Doble capa de planificación (SO anfitrión + hipervisor) y consumo de memoria/CPU por servicios gráficos y de escritorio del anfitrión. *(Nota: KVM/QEMU en Linux reduce este overhead al rango 3 % – 7 % por su diseño híbrido).* | **Despreciable (< 1 % – 2 %):** Ejecución nativa directa sobre el kernel del anfitrión sin emulación de hardware ni kernels invitados redundantes. Arranque en milisegundos y alta densidad. |
| **Administración de Memoria (*Overcommit* / *Ballooning*)** | **Avanzada y granular:** Soporta *overcommit* controlado, *Memory Ballooning* dinámico, deduplicación de páginas (TPS/KSM), compresión de memoria en RAM, soporte NUMA y *HugePages* (2 MB / 1 GB). | **Básica – Intermedia:** Asignación fija o *ballooning* limitado (VirtualBox/Workstation permiten sobreasignación moderada, pero sujeta al gestor de memoria virtual/swap del SO anfitrión, generando degradación rápida bajo presión). | **Dinámica por demanda (`cgroups v2`):** Sin reserva rígida previa; la memoria libre vuelve inmediatamente al host. Soporta límites duros (`memory.max`), blandos (`memory.high`) y OOM Killer por contenedor; no requiere *ballooning*. |
| **Soporte de Almacenamiento Compartido** | **Nativo y de nivel empresarial:** iSCSI, Fibre Channel (SAN), NFS, SMB 3.0, VMFS, CSV/S2D, Ceph RBD, GlusterFS y ZFS replicado. Permite *Live Migration*, *High Availability* y *thin provisioning* a escala de clúster. | **Limitado a entorno local:** Principalmente archivos locales en el sistema de archivos del host (VDI, VMDK, VHDX) y carpetas compartidas host-guest. El almacenamiento en red (NFS/iSCSI) depende del SO anfitrión o de montajes dentro del invitado. *(KVM/libvirt sí soporta pools NFS, iSCSI, Ceph y LVM).* | **Basado en volúmenes y drivers CSI:** Soporta *bind mounts*, NFS, CephFS/RBD, GlusterFS, iSCSI y almacenamiento distribuido mediante *Container Storage Interface* (CSI) en clústeres, además de capas *Copy-on-Write* (OverlayFS/ZFS). |
| **Rendimiento de Red** | **Muy alto (cercano a línea 10/25/100 Gbps):** Conmutadores virtuales avanzados (vSwitch, Open vSwitch, vDS), drivers paravirtualizados (`vmxnet3`, `virtio-net`, `netvsc`), *checksum offloading*, VLANs 802.1Q, VXLAN y **SR-IOV / DPDK**. | **Moderado:** Tráfico enrutado a través de la pila de red y drivers filtro del SO anfitrión (NAT de usuario lento en VirtualBox, mejorado con *Bridged* y `virtio-net`). Mayor latencia y *jitter* bajo alta concurrencia de paquetes. | **Muy alto (nativo con `host` / alto con `veth`/macvlan):** Uso de pares `veth`, *Linux Bridge*, `macvlan`, `ipvlan` o planos de datos acelerados con **eBPF/Cilium**. Latencia mínima; leve penalización solo cuando se usa encapsulación overlay (VXLAN/Geneve) con iptables. |
| **Aislamiento y Seguridad** | **Muy alto:** Kernel independiente por VM, separación por hardware (VT-x/EPT/IOMMU). Ideal para entornos *multi-tenant* y mezcla de Windows/Linux/BSD. | **Alto (dependiente del Host OS):** Aislamiento de kernel entre invitados, pero expuesto a la superficie de ataque más amplia de un sistema operativo de escritorio. | **Medio – Alto (kernel compartido):** Aislamiento por *namespaces*, `cgroups`, `seccomp`, SELinux/AppArmor y *userns*. Requiere endurecimiento adicional en escenarios *multi-tenant* hostiles. |
| **Heterogeneidad de SO** | **Total:** Ejecuta simultáneamente Windows, Linux, FreeBSD, Solaris, appliances de red, etc. | **Total:** Ejecuta cualquier SO compatible con la arquitectura del procesador (o incluso otras arquitecturas con QEMU). | **Restringida al kernel del host:** Contenedores Linux requieren kernel Linux (en Windows/macOS se apoyan internamente en una VM Linux). |

---

### 3.2 Matriz Técnica por Plataforma

| Plataforma | Clasificación | Overhead de CPU/RAM | Overcommit y Ballooning | Almacenamiento Compartido | Rendimiento de Red | Licenciamiento / Ecosistema |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Proxmox VE** | Tipo 1 (KVM + LXC) | Muy bajo (~2–4 % KVM; <1 % LXC) | KSM + `virtio-balloon` + cgroups (LXC) + NUMA | Ceph RBD/CephFS, NFS, iSCSI, SMB, GlusterFS, ZFS | Muy alto (`virtio-net`, OVS, SDN/VXLAN, SR-IOV) | Open Source (AGPLv3) + suscripción opcional de soporte |
| **VMware ESXi** | Tipo 1 (VMkernel) | Muy bajo (~2–4 %) | TPS, Ballooning (`vmmemctl`), compresión, swap cache | VMFS, vSAN, NFS, iSCSI, FC, NVMe-oF | Muy alto (`vmxnet3`, vDS, NSX, SR-IOV) | Propietario (Broadcom / suscripción empresarial) |
| **Hyper-V Server** | Tipo 1 (Microkernel) | Muy bajo (~2–5 %) | Dynamic Memory + Smart Paging + NUMA | CSV, SMB 3.0, iSCSI, FC, Storage Spaces Direct | Muy alto (`VMBus`, SR-IOV, VMQ, SET) | Incluido en Windows Server / Azure Stack HCI |
| **VirtualBox** | Tipo 2 (Hosted) | Medio–Alto (~12–22 %) | Ballooning básico vía Guest Additions (limitado) | Local (VDI/VMDK/VHD); iSCSI básico; Shared Folders | Moderado (`virtio-net` o Intel PRO/1000; NAT lento) | Open Source (GPLv3) + Extension Pack PUEL |
| **VMware Workstation** | Tipo 2 (Hosted) | Medio (~8–15 %) | Ajuste global de memoria reservada/swappable | Local (VMDK) y compartición con host/ESXi | Bueno (`vmxnet3` / `e1000e`, Virtual Network Editor) | Comercial (gratuito para uso personal/educativo desde 2024) |
| **KVM/QEMU + libvirt** | Híbrido (Kernel Tipo 1 + Userspace) | Bajo (~3–6 %) | KSM + `virtio-balloon` + `HugePages` + NUMA | Pools LVM, NFS, iSCSI, Ceph, GlusterFS, QCOW2 | Muy alto (`vhost-net`, `virtio-net`, macvtap, SR-IOV) | Open Source (GPLv2 / LGPL) |
| **LXC / Docker (OCI)** | Contenedores de SO | Despreciable (<1–2 %) | Dinámico vía `cgroups v2` (sin *ballooning*) | OverlayFS, ZFS, NFS, volúmenes CSI (Ceph/iSCSI) | Muy alto (`veth`, `macvlan`, `ipvlan`, eBPF) | Open Source (Apache 2.0 / LGPL) |

---

## 4. Criterios de Selección por Escenario de Red

Para implementar y gestionar servidores en distintos escenarios de red, la arquitectura elegida debe responder a requisitos operativos concretos:

1. **Centro de datos productivo con servicios heterogéneos y Alta Disponibilidad (HA):**
   - **Recomendación:** **Hipervisor Tipo 1** (**Proxmox VE**, **VMware ESXi** o **Hyper-V Server**).
   - **Justificación:** Minimiza el *overhead*, permite combinar servidores Windows (Active Directory) y Linux (DNS, Web, BD) con aislamiento de kernel, ofrece migración en vivo sobre almacenamiento compartido (Ceph/SAN/CSV) y segmentación VLAN/VXLAN a velocidad de línea.
2. **Entornos de desarrollo, laboratorios de redes y pruebas locales en equipo de trabajo:**
   - **Recomendación:** **Hipervisor Tipo 2** (**VirtualBox + Vagrant**, **VMware Workstation**) o **KVM/QEMU + libvirt** en Linux.
   - **Justificación:** Permite desplegar topologías reproducibles con múltiples adaptadores virtuales (Bridged, NAT, Host-Only, Red Interna), snapshots rápidos y exportación portable (OVA/OVF) sin dedicar hardware exclusivo.
3. **Despliegue de microservicios, CI/CD y alta densidad de aplicaciones web:**
   - **Recomendación:** **Contenedores de SO** (**Docker / containerd / Podman** o **LXC**) ejecutados preferentemente sobre nodos virtuales Tipo 1 o servidores bare-metal Linux.
   - **Justificación:** Arranque instantáneo, mínima huella de memoria, portabilidad entre entornos y escalado horizontal eficiente.
4. **Arquitectura híbrida recomendada en producción moderna (VMs + Contenedores):**
   - Combinar **Hipervisores Tipo 1** como capa de aislamiento de infraestructura, seguridad perimetral y almacenamiento persistente (bases de datos, DNS/DHCP, servidores de archivos), y ejecutar **contenedores** dentro de nodos Linux virtualizados para aplicaciones web y APIs.

---

## 5. Conclusiones

- La virtualización moderna aprovecha extensiones de hardware (**Intel VT-x/AMD-V**, **EPT/NPT**, **VT-d/SR-IOV**) que han reducido la brecha de rendimiento entre el metal desnudo y los **hipervisores Tipo 1** a menos del 5 % en la mayoría de las cargas de servidor.
- Los **hipervisores Tipo 2** siguen siendo insustituibles en estaciones de trabajo, docencia, automatización local con Vagrant y validación previa a producción, aunque su dependencia del sistema operativo anfitrión los descarta para clústeres críticos de alta disponibilidad.
- **KVM/QEMU** constituye un caso arquitectónico clave: opera como un hipervisor de nivel kernel en Linux (rendimiento Tipo 1) y a la vez puede consumirse en entornos de escritorio, siendo la base de plataformas líderes como Proxmox VE y grandes nubes públicas.
- Los **contenedores de sistema operativo** maximizan la eficiencia de cómputo y memoria al eliminar la duplicación de núcleos, pero no reemplazan por completo a las máquinas virtuales cuando se exige heterogeneidad de sistemas operativos o aislamiento estricto a nivel de kernel.

---

## 6. Referencias Técnicas

1. Popek, G. J., & Goldberg, R. P. (1974). *Formal Requirements for Virtualizable Third Generation Architectures*. Communications of the ACM, 17(7), 412–421.
2. Proxmox Server Solutions GmbH. *Proxmox VE Administration Guide*. Disponible en: https://pve.proxmox.com/pve-docs/
3. Broadcom / VMware. *vSphere Resource Management & ESXi Architecture Documentation*. Disponible en: https://docs.vmware.com/
4. Microsoft Learn. *Hyper-V Architecture and Virtualization Documentation*. Disponible en: https://learn.microsoft.com/windows-server/virtualization/hyper-v/
5. Linux Kernel Documentation. *KVM (Kernel-based Virtual Machine), Namespaces y Control Group v2*. Disponible en: https://www.kernel.org/doc/html/latest/
6. Oracle Corporation. *Oracle VM VirtualBox User Manual*. Disponible en: https://www.virtualbox.org/manual/
