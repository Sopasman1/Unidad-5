#!/usr/bin/env bash
# ==============================================================================
# Aprovisionamiento de srv-web: Web HTTPS (Nginx TLS 1.3 + PHP-FPM + Cliente NFS)
# Unidad 5 - Tarea 5.3 (Proyecto Integrador)
# ==============================================================================
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "[srv-web] Instalando Nginx, PHP-FPM, controlador MySQL y cliente NFS..."
apt-get update -y
apt-get install -y nginx php-fpm php-mysql nfs-common openssl ufw curl

# Ruta hacia la subred de clientes vía srv-core (10.50.10.10)
ip route replace 10.50.20.0/24 via 10.50.10.10 || true

# ------------------------------------------------------------------------------
# 1. Montaje de volumen compartido NFSv4 desde srv-data (10.50.10.30)
# ------------------------------------------------------------------------------
mkdir -p /var/www/corp/shared_nfs
if ! mountpoint -q /var/www/corp/shared_nfs; then
  mount -t nfs4 10.50.10.30:/srv/storage/nfs/webdata /var/www/corp/shared_nfs || true
  grep -q "/var/www/corp/shared_nfs" /etc/fstab || \
    echo "10.50.10.30:/srv/storage/nfs/webdata /var/www/corp/shared_nfs nfs4 defaults,_netdev,nofail 0 0" >> /etc/fstab
fi

# ------------------------------------------------------------------------------
# 2. Generación de certificado TLS autofirmado (PKI interna para www.corp.local)
# ------------------------------------------------------------------------------
mkdir -p /etc/nginx/ssl
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/nginx/ssl/corp.local.key \
  -out /etc/nginx/ssl/corp.local.crt \
  -subj "/C=MX/ST=Estado/L=Ciudad/O=ProyectoUnidad5/OU=Infraestructura/CN=www.corp.local" \
  -addext "subjectAltName=DNS:www.corp.local,DNS:web.corp.local,IP:10.50.10.20,IP:192.168.56.20"
chmod 600 /etc/nginx/ssl/corp.local.key

# ------------------------------------------------------------------------------
# 3. Aplicación PHP de diagnóstico que consulta MariaDB + volumen NFS
# ------------------------------------------------------------------------------
mkdir -p /var/www/corp/html
cat <<'PHP' > /var/www/corp/html/index.php
<?php
header('Content-Type: text/html; charset=utf-8');
$nfsBanner = @file_get_contents('/var/www/corp/shared_nfs/banner.txt') ?: 'Volumen NFS no montado';
$rows = [];
$dbStatus = 'CONECTADO';
try {
    $pdo = new PDO('mysql:host=10.50.10.30;dbname=infra_corp;charset=utf8mb4', 'web_app', 'CorpDB_2026!Segura', [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_TIMEOUT => 3,
    ]);
    $rows = $pdo->query('SELECT servicio, nodo, ip, puerto, estado FROM inventario_servicios')->fetchAll(PDO::FETCH_ASSOC);
} catch (Throwable $e) {
    $dbStatus = 'ERROR: ' . htmlspecialchars($e->getMessage());
}
?>
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <title>Portal Corporativo HTTPS - Unidad 5</title>
</head>
<body>
  <h1>Portal de Infraestructura Virtualizada (www.corp.local)</h1>
  <p><strong>Servidor Web:</strong> <?= htmlspecialchars(gethostname()) ?> (HTTPS TLS 1.3)</p>
  <p><strong>Estado Base de Datos (MariaDB 10.50.10.30):</strong> <?= $dbStatus ?></p>
  <p><strong>Almacenamiento NFSv4:</strong> <?= htmlspecialchars(trim($nfsBanner)) ?></p>
  <table border="1" cellpadding="6">
    <tr><th>Servicio</th><th>Nodo</th><th>IP</th><th>Puerto</th><th>Estado</th></tr>
    <?php foreach ($rows as $r): ?>
      <tr>
        <td><?= htmlspecialchars($r['servicio']) ?></td>
        <td><?= htmlspecialchars($r['nodo']) ?></td>
        <td><?= htmlspecialchars($r['ip']) ?></td>
        <td><?= htmlspecialchars($r['puerto']) ?></td>
        <td><?= htmlspecialchars($r['estado']) ?></td>
      </tr>
    <?php endforeach; ?>
  </table>
</body>
</html>
PHP

# ------------------------------------------------------------------------------
# 4. Configuración de Nginx con redirección HTTP->HTTPS y encabezados seguros
# ------------------------------------------------------------------------------
PHP_SOCK=$(find /run/php -name "php*-fpm.sock" | head -n 1)
cat <<EOF > /etc/nginx/sites-available/corp-https.conf
server {
    listen 80 default_server;
    server_name www.corp.local web.corp.local _;
    return 301 https://\$host\$request_uri;
}

server {
    listen 443 ssl http2 default_server;
    server_name www.corp.local web.corp.local _;

    ssl_certificate     /etc/nginx/ssl/corp.local.crt;
    ssl_certificate_key /etc/nginx/ssl/corp.local.key;
    ssl_protocols       TLSv1.2 TLSv1.3;
    ssl_ciphers         HIGH:!aNULL:!MD5;

    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;

    root /var/www/corp/html;
    index index.php index.html;

    location / {
        try_files \$uri \$uri/ =404;
    }

    location ~ \.php\$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:${PHP_SOCK};
    }

    location /health {
        return 200 "srv-web HTTPS OK\n";
        add_header Content-Type text/plain;
    }
}
EOF

rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/corp-https.conf /etc/nginx/sites-enabled/corp-https.conf
nginx -t
systemctl enable --now nginx
systemctl restart nginx

# Firewall UFW
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

echo "[srv-web] Nginx HTTPS (TLS 1.3), PHP-FPM y cliente NFS configurados correctamente."
