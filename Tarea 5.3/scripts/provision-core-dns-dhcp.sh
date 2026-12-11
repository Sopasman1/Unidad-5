#!/usr/bin/env bash
# ==============================================================================
# Aprovisionamiento de srv-core: DNS (BIND9) + DHCP (ISC DHCP) + Enrutamiento
# Unidad 5 - Tarea 5.3 (Proyecto Integrador)
# ==============================================================================
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "[srv-core] Instalando BIND9, ISC DHCP Server y herramientas de red..."
apt-get update -y
apt-get install -y bind9 bind9utils bind9-doc isc-dhcp-server ufw dnsutils net-tools

# Habilitar enrutamiento IPv4 entre corp_cli_net (10.50.20.0/24) y corp_srv_net (10.50.10.0/24)
cat <<'EOF' > /etc/sysctl.d/99-corp-router.conf
net.ipv4.ip_forward=1
EOF
sysctl -p /etc/sysctl.d/99-corp-router.conf

# ------------------------------------------------------------------------------
# 1. Configuración de DNS Autoritativo (BIND9) para la zona corp.local
# ------------------------------------------------------------------------------
cat <<'EOF' > /etc/bind/named.conf.options
options {
    directory "/var/cache/bind";
    recursion yes;
    allow-query { localhost; 10.50.10.0/24; 10.50.20.0/24; 192.168.56.0/24; };
    allow-recursion { localhost; 10.50.10.0/24; 10.50.20.0/24; 192.168.56.0/24; };
    listen-on { 127.0.0.1; 10.50.10.10; 10.50.20.10; 192.168.56.10; };
    listen-on-v6 { none; };
    forwarders {
        1.1.1.1;
        8.8.8.8;
    };
    dnssec-validation auto;
};
EOF

cat <<'EOF' > /etc/bind/named.conf.local
zone "corp.local" {
    type master;
    file "/etc/bind/zones/db.corp.local";
};

zone "10.50.10.in-addr.arpa" {
    type master;
    file "/etc/bind/zones/db.10.50.10";
};
EOF

mkdir -p /etc/bind/zones

# Zona directa corp.local
cat <<'EOF' > /etc/bind/zones/db.corp.local
$TTL    604800
@       IN      SOA     ns1.corp.local. admin.corp.local. (
                        2026121001 ; Serial
                        604800     ; Refresh
                        86400      ; Retry
                        2419200    ; Expire
                        604800 )   ; Negative Cache TTL
;
@       IN      NS      ns1.corp.local.

ns1     IN      A       10.50.10.10
core    IN      A       10.50.10.10
web     IN      A       10.50.10.20
www     IN      CNAME   web.corp.local.
data    IN      A       10.50.10.30
db      IN      CNAME   data.corp.local.
files   IN      CNAME   data.corp.local.
EOF

# Zona inversa 10.50.10.in-addr.arpa
cat <<'EOF' > /etc/bind/zones/db.10.50.10
$TTL    604800
@       IN      SOA     ns1.corp.local. admin.corp.local. (
                        2026121001 ; Serial
                        604800     ; Refresh
                        86400      ; Retry
                        2419200    ; Expire
                        604800 )   ; Negative Cache TTL
;
@       IN      NS      ns1.corp.local.

10      IN      PTR     ns1.corp.local.
20      IN      PTR     web.corp.local.
30      IN      PTR     data.corp.local.
EOF

named-checkconf
named-checkzone corp.local /etc/bind/zones/db.corp.local
named-checkzone 10.50.10.in-addr.arpa /etc/bind/zones/db.10.50.10
systemctl enable --now named || systemctl enable --now bind9
systemctl restart named || systemctl restart bind9

# ------------------------------------------------------------------------------
# 2. Configuración de DHCP (ISC DHCP Server) para la subred de clientes
# ------------------------------------------------------------------------------
CLI_IFACE=$(ip -o -4 addr show | awk '$4 ~ /^10\.50\.20\.10\// {print $2; exit}')
echo "INTERFACESv4=\"${CLI_IFACE}\"" > /etc/default/isc-dhcp-server
echo 'INTERFACESv6=""' >> /etc/default/isc-dhcp-server

cat <<'EOF' > /etc/dhcp/dhcpd.conf
default-lease-time 3600;
max-lease-time 7200;
authoritative;
ddns-update-style none;

subnet 10.50.20.0 netmask 255.255.255.0 {
    range 10.50.20.100 10.50.20.150;
    option routers 10.50.20.10;
    option subnet-mask 255.255.255.0;
    option domain-name "corp.local";
    option domain-name-servers 10.50.20.10;
}
EOF

dhcpd -t -cf /etc/dhcp/dhcpd.conf
systemctl enable --now isc-dhcp-server
systemctl restart isc-dhcp-server

# ------------------------------------------------------------------------------
# 3. Firewall UFW y política de reenvío controlada entre Clientes y Servidores
# ------------------------------------------------------------------------------
sed -i 's/^DEFAULT_FORWARD_POLICY=.*/DEFAULT_FORWARD_POLICY="DROP"/' /etc/default/ufw
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 53/tcp
ufw allow 53/udp
ufw allow 67/udp
# Permitir a clientes (10.50.20.0/24) acceder SOLO a HTTPS (srv-web) y Samba (srv-data), bloqueando acceso directo a MariaDB (3306)
ufw route allow proto tcp from 10.50.20.0/24 to 10.50.10.20 port 443
ufw route allow proto tcp from 10.50.20.0/24 to 10.50.10.20 port 80
ufw route allow proto tcp from 10.50.20.0/24 to 10.50.10.30 port 445
ufw route deny  proto tcp from 10.50.20.0/24 to 10.50.10.30 port 3306
ufw --force enable

echo "[srv-core] DNS (BIND9), DHCP y enrutamiento seguro configurados correctamente."
