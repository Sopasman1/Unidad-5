<#
.SYNOPSIS
    Despliegue automatizado del entorno virtualizado en Microsoft Hyper-V (Tarea 5.2).
.DESCRIPTION
    Crea tres conmutadores virtuales (External/Bridged, Internal/Host-Only y NAT Switch),
    aprovisiona dos máquinas virtuales de servidor Generación 2 con Memoria Dinámica,
    límites/pesos de vCPU, discos VHDX con aprovisionamiento fino (Dynamic) y una carpeta
    compartida SMB desde el anfitrión hacia los huéspedes.
.NOTES
    Requisitos: Windows 10/11 Pro/Enterprise o Windows Server con el rol Hyper-V habilitado
    y ejecución en una consola PowerShell con privilegios de Administrador.
#>

#Requires -RunAsAdministrator
#Requires -Modules Hyper-V

[CmdletBinding()]
param(
    [string]$VmRootPath       = "D:\HyperV\Unidad5_Tarea52",
    [string]$IsoPath          = "D:\ISOs\ubuntu-24.04-live-server-amd64.iso",
    [string]$PhysicalNicName  = "Ethernet",
    [string]$SharedFolderPath = "D:\HyperV\Shared_Unidad5"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Write-Host "=== [1/5] Creando estructura de directorios y carpeta compartida ===" -ForegroundColor Cyan
New-Item -ItemType Directory -Path $VmRootPath -Force | Out-Null
New-Item -ItemType Directory -Path $SharedFolderPath -Force | Out-Null

if (-not (Get-SmbShare -Name "U5_HyperV_Shared" -ErrorAction SilentlyContinue)) {
    New-SmbShare -Name "U5_HyperV_Shared" -Path $SharedFolderPath -FullAccess "Everyone" | Out-Null
    Write-Host "  Recurso compartido SMB creado: \\$env:COMPUTERNAME\U5_HyperV_Shared" -ForegroundColor Green
}

Write-Host "=== [2/5] Configurando conmutadores virtuales (Bridged / NAT / Host-Only) ===" -ForegroundColor Cyan

# 1. Switch Externo (Modo Puente / Bridged hacia la LAN física)
if (-not (Get-VMSwitch -Name "vSwitch-Bridged-LAN" -ErrorAction SilentlyContinue)) {
    $nic = Get-NetAdapter -Name $PhysicalNicName -ErrorAction SilentlyContinue
    if ($null -eq $nic) {
        $nic = Get-NetAdapter | Where-Object { $_.Status -eq "Up" } | Select-Object -First 1
    }
    New-VMSwitch -Name "vSwitch-Bridged-LAN" -NetAdapterName $nic.Name -AllowManagementOS $true | Out-Null
    Write-Host "  vSwitch-Bridged-LAN creado sobre adaptador físico: $($nic.Name)" -ForegroundColor Green
}

# 2. Switch Interno para NAT (Salida controlada a Internet para VMs backend)
if (-not (Get-VMSwitch -Name "vSwitch-NAT" -ErrorAction SilentlyContinue)) {
    New-VMSwitch -Name "vSwitch-NAT" -SwitchType Internal | Out-Null
    $natAdapter = Get-NetAdapter -Name "vEthernet (vSwitch-NAT)"
    New-NetIPAddress -IPAddress "172.20.0.1" -PrefixLength 24 -InterfaceIndex $natAdapter.ifIndex | Out-Null
    New-NetNat -Name "U5-NAT-Network" -InternalIPInterfaceAddressPrefix "172.20.0.0/24" | Out-Null
    Write-Host "  vSwitch-NAT y regla NetNat creados (172.20.0.0/24 -> GW 172.20.0.1)" -ForegroundColor Green
}

# 3. Switch Interno Host-Only / Segmentación Backend (Sin salida a Internet)
if (-not (Get-VMSwitch -Name "vSwitch-HostOnly-Backend" -ErrorAction SilentlyContinue)) {
    New-VMSwitch -Name "vSwitch-HostOnly-Backend" -SwitchType Internal | Out-Null
    $hoAdapter = Get-NetAdapter -Name "vEthernet (vSwitch-HostOnly-Backend)"
    New-NetIPAddress -IPAddress "192.168.60.1" -PrefixLength 24 -InterfaceIndex $hoAdapter.ifIndex | Out-Null
    Write-Host "  vSwitch-HostOnly-Backend creado (192.168.60.0/24 -> Host 192.168.60.1)" -ForegroundColor Green
}

# 4. Switch Privado puro (Aislamiento estricto VM <-> VM sin acceso al anfitrión)
if (-not (Get-VMSwitch -Name "vSwitch-Private-Isolated" -ErrorAction SilentlyContinue)) {
    New-VMSwitch -Name "vSwitch-Private-Isolated" -SwitchType Private | Out-Null
    Write-Host "  vSwitch-Private-Isolated creado (tráfico exclusivo entre VMs)" -ForegroundColor Green
}

function New-LabServerVM {
    param(
        [string]$VmName,
        [int]$CpuCount,
        [int]$CpuReserve,
        [int]$CpuMax,
        [int64]$MinRamBytes,
        [int64]$StartRamBytes,
        [int64]$MaxRamBytes,
        [uint64]$OsDiskSizeBytes,
        [uint64]$DataDiskSizeBytes,
        [string[]]$SwitchNames
    )

    if (Get-VM -Name $VmName -ErrorAction SilentlyContinue) {
        Write-Warning "  La VM $VmName ya existe; se omite su creación."
        return
    }

    $vmDir      = Join-Path $VmRootPath $VmName
    $osVhdPath  = Join-Path $vmDir "$VmName-os-thin.vhdx"
    $dataVhdPath = Join-Path $vmDir "$VmName-data-thin.vhdx"
    New-Item -ItemType Directory -Path $vmDir -Force | Out-Null

    # Crear discos VHDX con aprovisionamiento fino (-Dynamic)
    New-VHD -Path $osVhdPath   -SizeBytes $OsDiskSizeBytes   -Dynamic | Out-Null
    New-VHD -Path $dataVhdPath -SizeBytes $DataDiskSizeBytes -Dynamic | Out-Null

    # Crear VM Generación 2 conectada al primer switch
    New-VM -Name $VmName `
           -Generation 2 `
           -Path $VmRootPath `
           -MemoryStartupBytes $StartRamBytes `
           -VHDPath $osVhdPath `
           -SwitchName $SwitchNames[0] | Out-Null

    # Configurar Memoria Dinámica (asignación dinámica y buffer)
    Set-VMMemory -VMName $VmName `
                 -DynamicMemoryEnabled $true `
                 -MinimumBytes $MinRamBytes `
                 -StartupBytes $StartRamBytes `
                 -MaximumBytes $MaxRamBytes `
                 -Buffer 20 `
                 -Priority 50

    # Configurar vCPU con reserva y límite porcentual
    Set-VMProcessor -VMName $VmName `
                    -Count $CpuCount `
                    -Reserve $CpuReserve `
                    -Maximum $CpuMax `
                    -RelativeWeight 100

    # Deshabilitar Secure Boot para compatibilidad con distribuciones Linux (o usar MicrosoftUEFICertificateAuthority)
    Set-VMFirmware -VMName $VmName -EnableSecureBoot On -SecureBootTemplate "MicrosoftUEFICertificateAuthority"

    # Adjuntar disco de datos thin-provisioned
    Add-VMHardDiskDrive -VMName $VmName -Path $dataVhdPath

    # Adjuntar ISO de instalación si existe
    if (Test-Path $IsoPath) {
        Add-VMDvdDrive -VMName $VmName -Path $IsoPath
    }

    # Habilitar Servicios de Integración (incluye Guest Service Interface para intercambio de archivos)
    Enable-VMIntegrationService -VMName $VmName -Name "Guest Service Interface"

    # Agregar adaptadores de red adicionales
    for ($i = 1; $i -lt $SwitchNames.Count; $i++) {
        Add-VMNetworkAdapter -VMName $VmName -SwitchName $SwitchNames[$i] -Name "NIC_$($SwitchNames[$i])"
    }

    Write-Host "  VM $VmName aprovisionada correctamente con discos thin VHDX y memoria dinámica." -ForegroundColor Green
}

Write-Host "=== [3/5] Creando VM srv-hv-edge-01 (Bridged + Host-Only + Private) ===" -ForegroundColor Cyan
New-LabServerVM -VmName "srv-hv-edge-01" `
                -CpuCount 2 -CpuReserve 10 -CpuMax 80 `
                -MinRamBytes 1GB -StartRamBytes 2GB -MaxRamBytes 4GB `
                -OsDiskSizeBytes 30GB -DataDiskSizeBytes 20GB `
                -SwitchNames @("vSwitch-Bridged-LAN", "vSwitch-HostOnly-Backend", "vSwitch-Private-Isolated")

Write-Host "=== [4/5] Creando VM srv-hv-backend-01 (NAT + Host-Only + Private) ===" -ForegroundColor Cyan
New-LabServerVM -VmName "srv-hv-backend-01" `
                -CpuCount 2 -CpuReserve 10 -CpuMax 75 `
                -MinRamBytes 512MB -StartRamBytes 1536MB -MaxRamBytes 3GB `
                -OsDiskSizeBytes 30GB -DataDiskSizeBytes 40GB `
                -SwitchNames @("vSwitch-NAT", "vSwitch-HostOnly-Backend", "vSwitch-Private-Isolated")

Write-Host "=== [5/5] Resumen del despliegue en Hyper-V ===" -ForegroundColor Cyan
Get-VM -Name "srv-hv-*" | Select-Object Name, State, ProcessorCount, MemoryAssigned, DynamicMemoryEnabled | Format-Table -AutoSize
Get-VMNetworkAdapter -VMName "srv-hv-*" | Select-Object VMName, Name, SwitchName, MacAddress | Format-Table -AutoSize
Get-VHD -Path (Join-Path $VmRootPath "srv-hv-*\*.vhdx") | Select-Object Path, VhdType, @{N="ActualMB";E={[math]::Round($_.FileSize/1MB,2)}}, @{N="MaxGB";E={[math]::Round($_.Size/1GB,2)}} | Format-Table -AutoSize
