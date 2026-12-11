# Manual de Reconstrucción y Migración Paso a Paso (Tarea 5.3)

Este documento detalla los procedimientos completos para **reconstruir desde cero** la infraestructura del proyecto integrador mediante **Infraestructura como Código (IaC)** y para **migrar/importar los appliances OVA/OVF 2.0** en otro hipervisor.

---

## Requisitos Previos del Equipo Anfitrión

- **Procesador:** x86_64 con virtualización por hardware habilitada en BIOS/UEFI (**Intel VT-x** o **AMD-V**).
- **Memoria RAM recomendada:** Mínimo 12 GB (16 GB recomendados para operar simultáneamente los 4 nodos).
- **Espacio libre en disco:** 25 GB libres (gracias al *thin provisioning* el uso inicial real es ~8–10 GB).
- **Software requerido:**
  - Oracle VirtualBox 7.0 o superior (`VBoxManage` en el PATH).
  - HashiCorp Vagrant 2.4 o superior.
  - PowerShell 5.1 o PowerShell 7+ (Windows) para ejecutar los scripts de contingencia y exportación OVA.

---

## Método A: Reconstrucción Automatizada desde Código (IaC con Vagrant)

### Paso 1. Clonar el repositorio y entrar a la carpeta del proyecto

```powershell
git clone <URL_DE_TU_REPOSITORIO_GITHUB>
cd "Unidad 5\Tarea 5.3"
```

### Paso 2. Desplegar los nodos en orden de dependencia

Levantar primero `srv-core` (DNS/DHCP/Router), luego `srv-data` (MariaDB/NFS/Samba), después `srv-web` (HTTPS + montaje NFS) y finalmente `cli-test` (cliente DHCP):

```powershell
vagrant up srv-core
vagrant up srv-data
vagrant up srv-web
vagrant up cli-test
```

*(Alternativamente, `vagrant up` despliega los cuatro nodos en el orden definido en el `Vagrantfile`.)*

### Paso 3. Verificar el estado integral de los servicios

Ejecutar el script de validación extremo a extremo desde el cliente `cli-test`:

```powershell
vagrant ssh cli-test -c "sudo /usr/local/bin/test-integrador.sh"
```

**Resultados esperados:**
1. `cli-test` obtiene dirección IP en el rango `10.50.20.100`–`10.50.20.150` y DNS `10.50.20.10`.
2. `dig @10.50.20.10 www.corp.local +short` resuelve `web.corp.local.` → `10.50.10.20`.
3. `curl -sk https://10.50.10.20/health` responde `srv-web HTTPS OK`.
4. El portal `https://www.corp.local/` muestra **Base de Datos: CONECTADO**, la tabla de los 6 servicios y el banner leído desde **NFSv4**.
5. `smbclient //10.50.10.30/corp_shared -U corpuser%CorpSmb2026! -c "ls"` lista `LEEME.txt`.
6. La conexión directa desde `cli-test` a `10.50.10.30:3306` es **rechazada** (aislamiento de MariaDB confirmado).

---

## Método B: Ejecución de Prueba de Snapshots y Restauración Controlada

Una vez verificada la infraestructura en estado estable, ejecutar el script de contingencia desde PowerShell en la carpeta `Tarea 5.3`:

```powershell
.\scripts\contingencia-snapshots.ps1
```

Este script:
1. Toma la instantánea en caliente `snap-prod-estable` en `u5_t53_srv_web`.
2. Inyecta un fallo deliberado de sintaxis en `/etc/nginx/sites-available/corp-https.conf`.
3. Confirma la caída de `nginx.service`.
4. Apaga la VM, restaura el snapshot `snap-prod-estable` y vuelve a arrancar `u5_t53_srv_web`.
5. Mide el **RTO** en segundos y guarda la bitácora completa en `bitacora_contingencia.log`.

---

## Método C: Exportación y Migración mediante Appliances OVA / OVF 2.0

### 1. Exportar la infraestructura a OVA con verificación SHA-256

Para generar un archivo `.ova` por cada servidor (`srv-core`, `srv-web`, `srv-data`):

```powershell
.\scripts\export-appliance-ova.ps1
```

Para generar un único paquete consolidado multi-VM (`unidad5_infraestructura_integrada_v1.0.ova`):

```powershell
.\scripts\export-appliance-ova.ps1 -SingleBundle
```

El script generará los archivos `.ova` y el inventario con hashes en `.\exports_ova\manifest_migracion.json`.

### 2. Verificar integridad en el servidor destino antes de importar

```powershell
Get-FileHash .\exports_ova\u5_t53_srv_web.ova -Algorithm SHA256
# Comparar con el valor registrado en exports_ova\manifest_migracion.json
```

### 3. Importar el appliance en el hipervisor destino

- **En Oracle VirtualBox:**
  ```powershell
  VBoxManage import .\exports_ova\u5_t53_srv_core.ova --vsys 0 --vmname u5_t53_srv_core
  VBoxManage import .\exports_ova\u5_t53_srv_data.ova --vsys 0 --vmname u5_t53_srv_data
  VBoxManage import .\exports_ova\u5_t53_srv_web.ova  --vsys 0 --vmname u5_t53_srv_web
  ```
- **En Proxmox VE (extrayendo el `.ova` con `tar -xvf`):**
  ```bash
  tar -xvf u5_t53_srv_web.ova
  qm importovf 502 u5_t53_srv_web.ovf local-lvm --format qcow2
  ```
- **En VMware ESXi / Workstation:**
  - Desde vSphere Client / Workstation: **Archivo → Desplegar plantilla OVF / Abrir** y seleccionar el archivo `.ova`, asignando los *Port Groups* equivalentes a `corp_srv_net`, `corp_cli_net` y `Host-Only`.

### 4. Limpieza del entorno de laboratorio (opcional)

```powershell
vagrant destroy -f
```
