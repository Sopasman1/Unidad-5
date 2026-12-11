#!/usr/bin/env bash
# ==============================================================================
# Aprovisionamiento de srv-data: MariaDB + Almacenamiento (NFSv4 & Samba SMB3)
# Unidad 5 - Tarea 5.3 (Proyecto Integrador)
# ==============================================================================
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "[srv-data] Instalando MariaDB, servidor NFSv4 y Samba..."
apt-get update -y
apt-get install -y mariadb-server nfs-kernel-server samba ufw net-tools

# Ruta hacia subred de clientes a través de srv-core (10.50.10.10)
ip route replace 10.50.20.0/24 via 10.50.10.10 || true

# ------------------------------------------------------------------------------
# 1. Preparar disco secundario thin-provisioned (/dev/sdb - 30 GB dinámicos)
# ------------------------------------------------------------------------------
if [ -b /dev/sdb ] && ! blkid /dev/sdb >/dev/null 2>&1; then
  mkfs.ext4 -F -L CORP_STORAGE /dev/sdb
fi

mkdir -p /srv/storage
if [ -b /dev/sdb ] && ! mountpoint -q /srv/storage; then
  mount /dev/sdb /srv/storage
  grep -q "/srv/storage" /etc/fstab || echo "LABEL=CORP_STORAGE /srv/storage ext4 defaults,nofail 0 2" >> /etc/fstab
fi

mkdir -p /srv/storage/nfs/webdata /srv/storage/samba/corp_shared
chown -R nobody:nogroup /srv/storage/nfs/webdata
chmod 0775 /srv/storage/nfs/webdata

echo "Recurso compartido NFSv4 activo desde srv-data.corp.local (10.50.10.30)" > /srv/storage/nfs/webdata/banner.txt
echo "Repositorio corporativo SMB3 en srv-data.corp.local" > /srv/storage/samba/corp_shared/LEEME.txt

# ------------------------------------------------------------------------------
# 2. Configurar MariaDB escuchando solo en la red privada (10.50.10.30)
# ------------------------------------------------------------------------------
sed -i 's/^bind-address.*/bind-address = 10.50.10.30/' /etc/mysql/mariadb.conf.d/50-server.cnf
systemctl enable --now mariadb
systemctl restart mariadb

mariadb <<'SQL'
CREATE DATABASE IF NOT EXISTS infra_corp CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'web_app'@'10.50.10.20' IDENTIFIED BY 'CorpDB_2026!Segura';
GRANT SELECT, INSERT, UPDATE ON infra_corp.* TO 'web_app'@'10.50.10.20';
FLUSH PRIVILEGES;

USE infra_corp;
CREATE TABLE IF NOT EXISTS inventario_servicios (
    id INT AUTO_INCREMENT PRIMARY KEY,
    servicio VARCHAR(50) NOT NULL,
    nodo VARCHAR(50) NOT NULL,
    ip VARCHAR(20) NOT NULL,
    puerto VARCHAR(20) NOT NULL,
    estado VARCHAR(20) NOT NULL DEFAULT 'ACTIVO'
);

DELETE FROM inventario_servicios;
INSERT INTO inventario_servicios (servicio, nodo, ip, puerto, estado) VALUES
('DNS (BIND9)',          'srv-core.corp.local', '10.50.10.10', '53 TCP/UDP', 'ACTIVO'),
('DHCP (ISC DHCP)',      'srv-core.corp.local', '10.50.20.10', '67 UDP',     'ACTIVO'),
('Web HTTPS (Nginx)',    'srv-web.corp.local',  '10.50.10.20', '443 TCP',    'ACTIVO'),
('Base de Datos',        'srv-data.corp.local', '10.50.10.30', '3306 TCP',   'ACTIVO'),
('Almacenamiento NFSv4', 'srv-data.corp.local', '10.50.10.30', '2049 TCP',   'ACTIVO'),
('Almacenamiento SMB3',  'srv-data.corp.local', '10.50.10.30', '445 TCP',    'ACTIVO');
SQL

# ------------------------------------------------------------------------------
# 3. Configurar NFSv4 (exclusivo para srv-web 10.50.10.20)
# ------------------------------------------------------------------------------
cat <<'EOF' > /etc/exports
/srv/storage/nfs/webdata 10.50.10.20(rw,sync,no_subtree_check)
EOF
exportfs -ra
systemctl enable --now nfs-kernel-server

# ------------------------------------------------------------------------------
# 4. Configurar Samba SMB3 (recurso corporativo para clientes autenticados)
# ------------------------------------------------------------------------------
id -u corpuser >/dev/null 2>&1 || useradd -M -s /sbin/nologin corpuser
(echo "CorpSmb2026!"; echo "CorpSmb2026!") | smbpasswd -s -a corpuser
chown -R corpuser:corpuser /srv/storage/samba/corp_shared
chmod 0770 /srv/storage/samba/corp_shared

cat <<'EOF' >> /etc/samba/smb.conf

[corp_shared]
   comment = Almacenamiento Corporativo Unidad 5
   path = /srv/storage/samba/corp_shared
   browseable = yes
   read only = no
   valid users = corpuser
   server min protocol = SMB3
EOF

testparm -s >/dev/null
systemctl enable --now smbd
systemctl restart smbd

# ------------------------------------------------------------------------------
# 5. Firewall UFW estricto (principio de mínimo privilegio)
# ------------------------------------------------------------------------------
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow from 10.50.10.20 to 10.50.10.30 port 3306 proto tcp
ufw allow from 10.50.10.20 to 10.50.10.30 port 2049 proto tcp
ufw allow from 10.50.20.0/24 to 10.50.10.30 port 445 proto tcp
ufw allow from 192.168.56.0/24 to any port 445 proto tcp
ufw --force enable

echo "[srv-data] MariaDB, NFSv4 y Samba SMB3 configurados correctamente."
