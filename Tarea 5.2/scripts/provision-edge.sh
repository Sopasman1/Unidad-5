#!/usr/bin/env bash
# ==============================================================================
# Aprovisionamiento de srv-edge-01 (Bridged + Host-Only + Red Interna)
# Unidad 5 - Tarea 5.2
# ==============================================================================
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "[srv-edge-01] Actualizando paquetes e instalando utilidades de red..."
apt-get update -y
apt-get install -y nginx net-tools iputils-ping traceroute curl ufw tcpdump

# Configurar disco secundario con aprovisionamiento fino (/dev/sdb)
if [ -b /dev/sdb ] && ! blkid /dev/sdb >/dev/null 2>&1; then
  echo "[srv-edge-01] Formateando disco thin-provisioned /dev/sdb en ext4..."
  mkfs.ext4 -F -L EDGE_DATA /dev/sdb
fi

mkdir -p /srv/edge_data
if [ -b /dev/sdb ] && ! mountpoint -q /srv/edge_data; then
  mount /dev/sdb /srv/edge_data
  grep -q "/srv/edge_data" /etc/fstab || echo "LABEL=EDGE_DATA /srv/edge_data ext4 defaults,nofail 0 2" >> /etc/fstab
fi

# Configurar Nginx como proxy inverso hacia el backend en la red interna aislada
cat <<'EOF' > /etc/nginx/sites-available/edge-proxy.conf
server {
    listen 80 default_server;
    server_name _;

    location / {
        add_header X-Server-Role "srv-edge-01-bridged";
        proxy_pass http://10.10.20.20:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    location /health {
        return 200 "srv-edge-01 OK (Bridged: 192.168.1.50 | Host-Only: 192.168.56.10 | IntNet: 10.10.20.10)\n";
        add_header Content-Type text/plain;
    }
}
EOF

rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/edge-proxy.conf /etc/nginx/sites-enabled/edge-proxy.conf
nginx -t
systemctl enable --now nginx
systemctl reload nginx

# Reglas de firewall UFW: permitir SSH, HTTP y tráfico hacia red interna
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow in on eth2 to any port 22 proto tcp
ufw allow from 10.10.20.0/24
ufw --force enable

# Escribir evidencia en la carpeta compartida con el anfitrión
mkdir -p /mnt/shared_host
{
  echo "=== Evidencia de aprovisionamiento: srv-edge-01 ==="
  date -u
  ip -br addr
  df -h /srv/edge_data
} > /mnt/shared_host/edge_status.txt

echo "[srv-edge-01] Aprovisionamiento finalizado correctamente."
