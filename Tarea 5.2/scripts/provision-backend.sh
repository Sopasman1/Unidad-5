#!/usr/bin/env bash
# ==============================================================================
# Aprovisionamiento de srv-backend-01 (NAT + Host-Only + Red Interna Aislada)
# Unidad 5 - Tarea 5.2
# ==============================================================================
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "[srv-backend-01] Instalando herramientas de diagnóstico y Python..."
apt-get update -y
apt-get install -y python3 net-tools iputils-ping traceroute curl ufw

# Formatear y montar disco thin-provisioned (/dev/sdb - 20 GB dinámicos)
if [ -b /dev/sdb ] && ! blkid /dev/sdb >/dev/null 2>&1; then
  echo "[srv-backend-01] Formateando disco thin-provisioned /dev/sdb en ext4..."
  mkfs.ext4 -F -L BACKEND_DATA /dev/sdb
fi

mkdir -p /srv/backend_data
if [ -b /dev/sdb ] && ! mountpoint -q /srv/backend_data; then
  mount /dev/sdb /srv/backend_data
  grep -q "/srv/backend_data" /etc/fstab || echo "LABEL=BACKEND_DATA /srv/backend_data ext4 defaults,nofail 0 2" >> /etc/fstab
fi

# Crear servicio backend HTTP que escucha EXCLUSIVAMENTE en la red interna (10.10.20.20:8080)
cat <<'EOF' > /srv/backend_data/index.html
<!DOCTYPE html>
<html lang="es">
<head><meta charset="utf-8"><title>Backend Aislado</title></head>
<body>
  <h1>srv-backend-01 (Red Interna 10.10.20.20:8080)</h1>
  <p>Acceso autorizado únicamente a través del proxy en la red interna segmentada.</p>
</body>
</html>
EOF

cat <<'EOF' > /etc/systemd/system/backend-api.service
[Unit]
Description=Servicio Backend Aislado (Tarea 5.2)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=/srv/backend_data
ExecStart=/usr/bin/python3 -m http.server 8080 --bind 10.10.20.20
Restart=always

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now backend-api.service

# Endurecimiento con UFW: aislar el puerto 8080 exclusivamente para srv-edge-01 (10.10.20.10)
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow from 192.168.56.1 to any port 22 proto tcp
ufw allow from 10.0.2.0/24 to any port 22 proto tcp
ufw allow from 10.10.20.10 to 10.10.20.20 port 8080 proto tcp
ufw allow from 10.10.20.10 proto icmp
ufw --force enable

# Evidencia en carpeta compartida con el anfitrión
mkdir -p /mnt/shared_host
{
  echo "=== Evidencia de aprovisionamiento: srv-backend-01 ==="
  date -u
  ip -br addr
  df -h /srv/backend_data
  ss -tlnp | grep 8080 || true
} > /mnt/shared_host/backend_status.txt

echo "[srv-backend-01] Aprovisionamiento finalizado correctamente."
