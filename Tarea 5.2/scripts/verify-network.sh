#!/usr/bin/env bash
# ==============================================================================
# Script de verificación de conectividad, aislamiento y recursos virtuales
# Ejecutar dentro de srv-edge-01 o srv-backend-01 (Tarea 5.2)
# ==============================================================================
set -euo pipefail

HOST_NAME=$(hostname)
echo "=================================================================="
echo "  PRUEBAS DE RED Y RECURSOS - NODO: ${HOST_NAME}"
echo "  Fecha UTC: $(date -u '+%Y-%m-%d %H:%M:%S')"
echo "=================================================================="

echo ""
echo "[1] Interfaces y direccionamiento IP:"
ip -br addr

echo ""
echo "[2] Tabla de enrutamiento:"
ip route

echo ""
echo "[3] Recursos asignados (vCPU, RAM y almacenamiento thin):"
echo "  vCPUs disponibles : $(nproc)"
free -h
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINT

echo ""
echo "[4] Verificación de carpeta compartida anfitrión <-> huésped:"
if mountpoint -q /mnt/shared_host || [ -d /mnt/shared_host ]; then
  ls -la /mnt/shared_host
else
  echo "  [ADVERTENCIA] /mnt/shared_host no está montada."
fi

echo ""
echo "[5] Pruebas de conectividad e interconexión:"
test_ping() {
  local target="$1"
  local desc="$2"
  if ping -c 2 -W 2 "$target" >/dev/null 2>&1; then
    echo "  [OK]    ${desc} (${target}) -> ALCANZABLE"
  else
    echo "  [BLOQ]  ${desc} (${target}) -> NO ALCANZABLE"
  fi
}

test_ping "192.168.56.1"  "Anfitrión (Host-Only)"
test_ping "192.168.56.10" "srv-edge-01 (Host-Only)"
test_ping "192.168.56.20" "srv-backend-01 (Host-Only)"
test_ping "10.10.20.10"   "srv-edge-01 (Red Interna)"
test_ping "10.10.20.20"   "srv-backend-01 (Red Interna)"
test_ping "1.1.1.1"       "Salida a Internet vía NAT"

echo ""
echo "[6] Prueba de servicio segmentado (HTTP Backend en 10.10.20.20:8080):"
if curl -sS --max-time 3 http://10.10.20.20:8080 | grep -q "srv-backend-01"; then
  echo "  [OK]    Servicio backend accesible en red interna 10.10.20.20:8080"
else
  echo "  [INFO]  Servicio backend no accesible desde este origen (verificar regla UFW)."
fi

echo ""
echo "[7] Prueba de aislamiento (puerto 8080 NO debe responder por Host-Only 192.168.56.20):"
if curl -sS --max-time 2 http://192.168.56.20:8080 >/dev/null 2>&1; then
  echo "  [FALLO] El puerto 8080 quedó expuesto por Host-Only!"
else
  echo "  [OK]    Aislamiento confirmado: 192.168.56.20:8080 rechaza conexiones."
fi

echo "=================================================================="
