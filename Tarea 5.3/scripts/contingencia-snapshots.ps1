<#
.SYNOPSIS
    Automatización de Snapshots, Inyección Controlada de Fallo y Restauración (Tarea 5.3).
.DESCRIPTION
    1. Toma una instantánea (snapshot) limpia de los nodos productivos en VirtualBox.
    2. Inyecta un fallo controlado de configuración en srv-web (sintaxis inválida en Nginx).
    3. Verifica la indisponibilidad del servicio HTTPS.
    4. Apaga la VM afectada, restaura la instantánea estable y mide el tiempo de recuperación (RTO).
    5. Valida que el servicio HTTPS responda nuevamente con código HTTP 200 y guarda la bitácora.
#>

[CmdletBinding()]
param(
    [string]$VmName       = "u5_t53_srv_web",
    [string]$VagrantNode  = "srv-web",
    [string]$SnapshotName = "snap-prod-estable",
    [string]$HealthUrl    = "https://192.168.56.20/health",
    [string]$LogPath      = ".\bitacora_contingencia.log"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Write-Log {
    param([string]$Message)
    $line = "[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Message
    Write-Host $line
    Add-Content -Path $LogPath -Value $line
}

# Verificar disponibilidad de VBoxManage
$vbox = Get-Command VBoxManage -ErrorAction SilentlyContinue
if (-not $vbox) {
    $defaultVbox = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
    if (Test-Path $defaultVbox) { $vbox = $defaultVbox }
    else { throw "No se encontró VBoxManage en el PATH ni en $defaultVbox." }
} else {
    $vbox = $vbox.Source
}

Write-Log "=== INICIO DE PRUEBA CONTROLADA DE CONTINGENCIA Y SNAPSHOTS ($VmName) ==="

# Paso 1: Verificar servicio operativo antes del snapshot
Write-Log "[Paso 1] Verificando salud previa del servicio HTTPS en $HealthUrl..."
& vagrant ssh $VagrantNode -c "curl -sk https://127.0.0.1/health" | ForEach-Object { Write-Log "  Pre-check: $_" }

# Paso 2: Crear snapshot en caliente (live snapshot)
Write-Log "[Paso 2] Creando snapshot base '$SnapshotName' en $VmName..."
& $vbox snapshot $VmName take $SnapshotName --description "Estado estable pre-contingencia Unidad 5 Tarea 5.3" --live
& $vbox snapshot $VmName list | ForEach-Object { Write-Log "  $_" }

# Paso 3: Inyectar fallo controlado de configuración en Nginx
Write-Log "[Paso 3] Inyectando fallo de configuración controlado en /etc/nginx/sites-available/corp-https.conf..."
& vagrant ssh $VagrantNode -c "sudo bash -c 'echo \"DIRECTIVA_CORRUPTA_FALLO_CONTROLADO;;;\" >> /etc/nginx/sites-available/corp-https.conf && systemctl restart nginx || true'"

# Paso 4: Confirmar caída del servicio
Write-Log "[Paso 4] Verificando indisponibilidad del servicio tras fallo inyectado..."
$statusAfterFault = & vagrant ssh $VagrantNode -c "systemctl is-active nginx || true"
Write-Log "  Estado de systemd nginx tras fallo: $statusAfterFault"

# Paso 5: Restauración controlada del snapshot y medición de RTO
$sw = [System.Diagnostics.Stopwatch]::StartNew()
Write-Log "[Paso 5] Deteniendo VM afectada y restaurando snapshot '$SnapshotName'..."
& $vbox controlvm $VmName poweroff
Start-Sleep -Seconds 3
& $vbox snapshot $VmName restore $SnapshotName
& $vbox startvm $VmName --type headless

# Esperar a que el servicio HTTPS vuelva a responder
$recovered = $false
for ($i = 1; $i -le 30; $i++) {
    Start-Sleep -Seconds 2
    try {
        $resp = & vagrant ssh $VagrantNode -c "curl -sk --max-time 2 https://127.0.0.1/health" 2>$null
        if ($resp -match "OK") {
            $recovered = $true
            break
        }
    } catch { }
}
$sw.Stop()

if ($recovered) {
    $rto = [math]::Round($sw.Elapsed.TotalSeconds, 2)
    Write-Log "[Paso 6] RESTAURACIÓN EXITOSA. Servicio HTTPS operativo nuevamente. RTO medido: ${rto} segundos."
} else {
    Write-Log "[ERROR] El servicio no respondió dentro del tiempo límite esperado."
    exit 1
}

Write-Log "=== FIN DE PRUEBA CONTROLADA DE CONTINGENCIA ==="
