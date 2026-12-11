# Tarea 5.2: Despliegue de Entorno Virtualizado y Gestión de Redes Virtuales

Esta carpeta contiene el reporte técnico y los scripts de automatización para desplegar entornos virtualizados con redes **Bridged**, **NAT**, **Host-Only** y **Red Interna** en tres tecnologías de hipervisor (**VirtualBox + Vagrant**, **Microsoft Hyper-V** y **KVM/QEMU + libvirt**).

## Estructura de Archivos

```text
Tarea 5.2/
├── Tarea_5.2_Reporte_Redes_Virtuales.md   # Reporte técnico completo (diagramas, configs y pruebas)
├── README.md                              # Guía de despliegue y uso
├── Vagrantfile                            # Automatización multi-VM en Oracle VirtualBox
├── scripts/
│   ├── provision-edge.sh                  # Aprovisionamiento de srv-edge-01 (Nginx Proxy + UFW + Thin disk)
│   ├── provision-backend.sh               # Aprovisionamiento de srv-backend-01 (Backend aislado en IntNet)
│   ├── verify-network.sh                  # Pruebas automatizadas de conectividad, aislamiento y recursos
│   └── hyperv/
│       └── deploy-hyperv-lab.ps1          # Despliegue automatizado en Microsoft Hyper-V (vSwitches + VMs Gen 2)
└── libvirt/
    ├── net-isolated-backend.xml           # Definición de red virtual aislada/Host-Only en libvirt
    └── srv-backend-01.xml                 # Definición de dominio KVM/QEMU con QCOW2 thin, balloon y virtiofs
```

## Guía Rápida de Despliegue

### Opción 1: Oracle VirtualBox + Vagrant

**Requisitos:** VirtualBox 7.x y Vagrant 2.4+.

```powershell
# 1. Levantar y aprovisionar ambas máquinas virtuales (srv-edge-01 y srv-backend-01)
vagrant up

# 2. Verificar el estado y ejecutar las pruebas de red y aislamiento
vagrant ssh srv-edge-01 -c "sudo bash /vagrant/scripts/verify-network.sh"
vagrant ssh srv-backend-01 -c "sudo bash /vagrant/scripts/verify-network.sh"

# 3. Comprobar la sincronización de carpeta compartida desde el anfitrión
Get-Content .\shared_data\edge_status.txt
Get-Content .\shared_data\backend_status.txt

# 4. Probar el proxy inverso por la IP Host-Only o Bridged
curl http://192.168.56.10/health
curl http://192.168.56.10/
```

### Opción 2: Microsoft Hyper-V (PowerShell)

**Requisitos:** Windows Pro/Enterprise/Server con el rol Hyper-V habilitado y consola PowerShell como Administrador.

```powershell
.\scripts\hyperv\deploy-hyperv-lab.ps1 -VmRootPath "D:\HyperV\Unidad5_Tarea52" -PhysicalNicName "Ethernet"
```

### Opción 3: KVM/QEMU + libvirt (Linux)

```bash
# Crear discos thin-provisioned QCOW2
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/srv-kvm-os.qcow2 25G
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/srv-kvm-data.qcow2 40G
sudo mkdir -p /srv/host_shared_u5

# Definir red aislada y máquina virtual
sudo virsh net-define libvirt/net-isolated-backend.xml
sudo virsh net-autostart net-isolated-backend
sudo virsh net-start net-isolated-backend
sudo virsh define libvirt/srv-backend-01.xml
```
