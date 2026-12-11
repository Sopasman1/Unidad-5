<#
.SYNOPSIS
    Exportación de infraestructura virtualizada a plantillas/appliances OVA (OVF 2.0) (Tarea 5.3).
.DESCRIPTION
    Realiza el apagado ordenado de las VMs del proyecto integrador, exporta cada servidor
    o el conjunto completo como appliance estándar OVA (OVF 2.0 + manifiesto + compresión),
    genera hashes SHA-256 para verificación de integridad durante la migración y crea un
    inventario JSON del paquete exportado.
#>

[CmdletBinding()]
param(
    [string[]]$VmNames   = @("u5_t53_srv_core", "u5_t53_srv_web", "u5_t53_srv_data"),
    [string]$OutputDir   = ".\exports_ova",
    [string]$BundleName  = "unidad5_infraestructura_integrada_v1.0.ova",
    [switch]$SingleBundle
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$vbox = Get-Command VBoxManage -ErrorAction SilentlyContinue
if (-not $vbox) {
    $defaultVbox = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
    if (Test-Path $defaultVbox) { $vbox = $defaultVbox }
    else { throw "No se encontró VBoxManage en el PATH ni en $defaultVbox." }
} else {
    $vbox = $vbox.Source
}

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$exportedFiles = @()

Write-Host "=== [1/3] Apagado ordenado (ACPI) de las VMs antes de exportar ===" -ForegroundColor Cyan
foreach ($vm in $VmNames) {
    $info = & $vbox showvminfo $vm --machinereadable
    if ($info -match 'VMState="running"') {
        Write-Host "  Apagando $vm mediante señal ACPI..." -ForegroundColor Yellow
        & $vbox controlvm $vm acpipowerbutton
        Start-Sleep -Seconds 15
    } else {
        Write-Host "  $vm ya se encuentra apagada." -ForegroundColor Green
    }
}

Write-Host "=== [2/3] Exportando en formato estándar OVA (OVF 2.0 + manifiesto) ===" -ForegroundColor Cyan
if ($SingleBundle) {
    $outPath = Join-Path $OutputDir $BundleName
    $exportArgs = @("export") + $VmNames + @(
        "--output", $outPath,
        "--ovf20",
        "--manifest",
        "--options", "nomacs",
        "--vsys", "0",
        "--product", "Infraestructura Integrada Unidad 5 (DNS/DHCP/HTTPS/DB/Storage)",
        "--version", "1.0.0"
    )
    & $vbox @exportArgs
    $exportedFiles += $outPath
} else {
    foreach ($vm in $VmNames) {
        $outPath = Join-Path $OutputDir "${vm}.ova"
        Write-Host "  Exportando $vm -> $outPath ..." -ForegroundColor Yellow
        & $vbox export $vm `
            --output $outPath `
            --ovf20 `
            --manifest `
            --options nomacs `
            --vsys 0 `
            --product "Unidad 5 - $vm" `
            --version "1.0.0"
        $exportedFiles += $outPath
    }
}

Write-Host "=== [3/3] Generando hashes SHA-256 e inventario de migración ===" -ForegroundColor Cyan
$manifest = @()
foreach ($file in $exportedFiles) {
    if (Test-Path $file) {
        $hash = Get-FileHash -Path $file -Algorithm SHA256
        $sizeMB = [math]::Round((Get-Item $file).Length / 1MB, 2)
        $manifest += [PSCustomObject]@{
            Archivo     = (Split-Path $file -Leaf)
            TamanoMB    = $sizeMB
            SHA256      = $hash.Hash
            ExportadoEn = $timestamp
        }
        Write-Host "  [OK] $(Split-Path $file -Leaf) (${sizeMB} MB) | SHA256: $($hash.Hash.Substring(0,16))..." -ForegroundColor Green
    }
}

$manifestPath = Join-Path $OutputDir "manifest_migracion.json"
$manifest | ConvertTo-Json -Depth 3 | Set-Content -Path $manifestPath -Encoding UTF8
Write-Host "Manifiesto guardado en: $manifestPath" -ForegroundColor Cyan
