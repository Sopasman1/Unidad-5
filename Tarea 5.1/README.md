# Tarea 5.1: Estudio Analítico de Arquitecturas de Virtualización e Hipervisores

Esta carpeta contiene la documentación técnica correspondiente a la **Tarea 5.1** de la **Unidad 5: Virtualización**.

## Contenido

- [`Tarea_5.1_Estudio_Analitico_Virtualizacion.md`](./Tarea_5.1_Estudio_Analitico_Virtualizacion.md): Documento principal con el marco analítico completo, principios de virtualización (Teorema de Popek y Goldberg, VT-x/AMD-V, EPT/NPT, IOMMU/SR-IOV), diagramas de arquitectura en Mermaid para Hipervisores Tipo 1, Hipervisores Tipo 2 (incluyendo precisión técnica sobre KVM/QEMU) y Contenedores de SO, además de las tablas comparativas técnicas y criterios de selección.

## Resumen de Tecnologías Evaluadas

| Categoría | Tecnologías Analizadas |
| :--- | :--- |
| **Hipervisores Tipo 1 (Bare-Metal)** | Proxmox VE, VMware ESXi, Microsoft Hyper-V Server |
| **Hipervisores Tipo 2 (Hosted) / Híbridos** | Oracle VirtualBox, VMware Workstation/Player, KVM/QEMU + libvirt |
| **Contenedores de Sistema Operativo** | LXC/LXD, Docker / containerd / Podman |

## Criterios Técnicos Comparados

1. **Sobrecarga de hardware (*overhead*)** de CPU, memoria y E/S.
2. **Administración de memoria**: *overcommit*, *ballooning*, KSM/TPS, NUMA y *HugePages*.
3. **Soporte de almacenamiento compartido**: iSCSI, NFS, Fibre Channel, Ceph, VMFS, CSV y drivers CSI.
4. **Rendimiento de red**: controladores paravirtualizados (`virtio-net`, `vmxnet3`, `netvsc`), vSwitches, OVS, `veth`/eBPF y SR-IOV.
