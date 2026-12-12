#!/bin/bash
set -euo pipefail

# Evitar preguntas interactivas durante la instalación de paquetes
export DEBIAN_FRONTEND=noninteractive

# Cargar variables de entorno (.env si existe; si no, .env.example para despliegue automático)
# Se eliminan posibles retornos de carro de Windows (CRLF) y BOM UTF-8
ENV_FILE="/vagrant/.env"
if [ ! -f "$ENV_FILE" ]; then
    ENV_FILE="/vagrant/.env.example"
fi
source <(sed '1s/^\xEF\xBB\xBF//; s/\r$//' "$ENV_FILE")

echo "=== [1/5] Actualizando repositorios e instalando pila LEMP ==="
apt-get update -y
apt-get install -y \
    nginx \
    mariadb-server \
    php-fpm \
    php-mysql \
    php-curl \
    php-gd \
    php-intl \
    php-mbstring \
    php-soap \
    php-xml \
    php-xmlrpc \
    php-zip \
    php-imagick \
    curl \
    wget \
    unzip \
    openssl

# Detectar versión de PHP instalada (en Debian 12 es 8.2)
PHP_VER=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')

echo "=== [2/5] Configurando MariaDB (solo acceso local y base de datos) ==="
# Asegurar que MariaDB escuche únicamente en 127.0.0.1
MARIADB_CONF="/etc/mysql/mariadb.conf.d/50-server.cnf"
if grep -qE "^#?\s*bind-address" "$MARIADB_CONF"; then
    sed -i 's/^#\?\s*bind-address.*/bind-address = 127.0.0.1/' "$MARIADB_CONF"
else
    echo "bind-address = 127.0.0.1" >> "$MARIADB_CONF"
fi

systemctl enable mariadb
systemctl restart mariadb

# Crear base de datos y usuario con permisos restringidos solo a esa BD
mariadb -u root <<MYSQL_EOF
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
ALTER USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
MYSQL_EOF

echo "=== [3/5] Ajustando límites de subida (64 MB) en PHP-FPM ==="
PHP_INI="/etc/php/${PHP_VER}/fpm/php.ini"
sed -i 's/^\s*upload_max_filesize\s*=.*/upload_max_filesize = 64M/' "$PHP_INI"
sed -i 's/^\s*post_max_size\s*=.*/post_max_size = 64M/' "$PHP_INI"
sed -i 's/^\s*memory_limit\s*=.*/memory_limit = 256M/' "$PHP_INI"
sed -i 's/^\s*max_execution_time\s*=.*/max_execution_time = 120/' "$PHP_INI"

systemctl enable "php${PHP_VER}-fpm"
systemctl restart "php${PHP_VER}-fpm"

echo "=== [4/5] Configurando límite de subida (64 MB) y sitio base en Nginx ==="
# Límite global de subida en Nginx
cat <<'EOF' > /etc/nginx/conf.d/uploads.conf
client_max_body_size 64M;
EOF

# Crear directorio raíz para WordPress
mkdir -p /var/www/wordpress
chown -R www-data:www-data /var/www/wordpress

# Configuración inicial HTTP para WordPress (luego https.sh activará SSL y redirección)
cat <<EOF > /etc/nginx/sites-available/wordpress
server {
    listen 80;
    listen [::]:80;
    server_name localhost;

    root /var/www/wordpress;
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

rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/wordpress /etc/nginx/sites-enabled/wordpress

echo "=== [5/5] Verificando y reiniciando Nginx ==="
nginx -t
systemctl enable nginx
systemctl restart nginx

echo "=== Pila LEMP instalada y configurada correctamente ==="