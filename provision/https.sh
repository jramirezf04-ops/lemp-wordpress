#!/bin/bash
set -euo pipefail

# Cargar variables de entorno (.env si existe; si no, .env.example)
ENV_FILE="/vagrant/.env"
if [ ! -f "$ENV_FILE" ]; then
    ENV_FILE="/vagrant/.env.example"
fi
source <(sed '1s/^\xEF\xBB\xBF//; s/\r$//' "$ENV_FILE")

WP_PATH="/var/www/wordpress"
SSL_DIR="/etc/nginx/ssl"
PHP_VER=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')

echo "=== [1/4] Generando certificado SSL autofirmado con SAN para localhost ==="
mkdir -p "$SSL_DIR"

if [ ! -f "$SSL_DIR/localhost.crt" ] || [ ! -f "$SSL_DIR/localhost.key" ]; then
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
        -keyout "$SSL_DIR/localhost.key" \
        -out "$SSL_DIR/localhost.crt" \
        -subj "/C=ES/ST=Espana/L=Local/O=JavierRamirez/OU=ASIR2/CN=localhost" \
        -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
fi

chmod 600 "$SSL_DIR/localhost.key"
chmod 644 "$SSL_DIR/localhost.crt"

echo "=== [2/4] Configurando Nginx con HTTPS, HTTP/2 y redirección 8080 -> 8443 ==="
cat <<EOF > /etc/nginx/sites-available/wordpress
server {
    listen 80;
    listen [::]:80;
    server_name localhost;

    # Redirección permanente a HTTPS teniendo en cuenta el puerto mapeado 8443
    return 301 https://localhost:8443\$request_uri;
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name localhost;

    ssl_certificate     ${SSL_DIR}/localhost.crt;
    ssl_certificate_key ${SSL_DIR}/localhost.key;
    ssl_protocols       TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers on;

    root ${WP_PATH};
    index index.php index.html;

    location / {
        try_files \$uri \$uri/ /index.php?\$args;
    }

    location ~ \.php\$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/php${PHP_VER}-fpm.sock;
    }

    location ~ /\.ht {
        deny all;
    }
}
EOF

echo "=== [3/4] Asegurando configuración HTTPS en WordPress ==="
wp_cmd() {
    sudo -u www-data WP_CLI_CACHE_DIR=/tmp/wp-cli-cache wp --path="$WP_PATH" "$@"
}

wp_cmd option update home "$WP_URL"
wp_cmd option update siteurl "$WP_URL"
wp_cmd config set FORCE_SSL_ADMIN true --raw

chown www-data:www-data "$WP_PATH/wp-config.php"
chmod 640 "$WP_PATH/wp-config.php"

echo "=== [4/4] Comprobando sintaxis y reiniciando Nginx ==="
nginx -t
systemctl restart nginx

echo "=== HTTPS y HTTP/2 configurados correctamente ==="