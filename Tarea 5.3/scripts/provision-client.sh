#!/usr/bin/env bash
# ==============================================================================
# Aprovisionamiento de cli-test: Cliente DHCP y script de verificación E2E
# Unidad 5 - Tarea 5.3 (Proyecto Integrador)
# ==============================================================================
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "[cli-test] Instalando utilidades cliente (DNS, HTTP, SMB, red)..."
apt-get update -y
apt-get install -y dnsutils curl smbclient cifs-utils iputils-ping net-tools isc-dhcp-client

# Solicitar concesión DHCP en la interfaz conectada a corp_cli_net (eth2)
if ip link show eth2 >/dev/null 2>&1; then
  ip link set eth2 up
  dhclient -v eth2 || true
fi

# Script ejecutable de pruebas integrales extremo a extremo (E2E)
cat <<'EOF' > /usr/local/bin/test-integrador.sh
#!/usr/bin/env bash
set -euo pipefail

echo "================================================================"
echo "  VERIFICACIÓN INTEGRAL DE SERVICIOS - PROYECTO UNIDAD 5 (5.3)"
echo "================================================================"

echo "[1] Concesión DHCP en red de clientes (10.50.20.0/24):"
ip -br addr show eth2 || ip -br addr

echo ""
echo "[2] Resolución DNS directa e inversa contra srv-core (10.50.20.10):"
dig @10.50.20.10 www.corp.local +short
dig @10.50.20.10 db.corp.local +short
dig @10.50.20.10 -x 10.50.10.20 +short

echo ""
echo "[3] Validación Web HTTPS + Integración MariaDB + Volumen NFS:"
curl -sk https://10.50.10.20/health
curl -sk --resolve www.corp.local:443:10.50.10.20 https://www.corp.local/ | grep -E "CONECTADO|NFSv4" || true

echo ""
echo "[4] Validación de Almacenamiento Corporativo Samba SMB3 (files.corp.local):"
smbclient //10.50.10.30/corp_shared -U corpuser%CorpSmb2026! -c "ls" || true

echo ""
echo "[5] Validación de Aislamiento de Base de Datos (puerto 3306 bloqueado a clientes):"
if timeout 3 bash -c "</dev/tcp/10.50.10.30/3306" 2>/dev/null; then
  echo "  [FALLO] MariaDB accesible directamente desde la red de clientes."
else
  echo "  [OK]    Aislamiento confirmado: acceso directo a TCP/3306 bloqueado."
fi
echo "================================================================"
EOF
chmod +x /usr/local/bin/test-integrador.sh

echo "[cli-test] Aprovisionamiento finalizado. Ejecute 'sudo /usr/local/bin/test-integrador.sh' para probar."
