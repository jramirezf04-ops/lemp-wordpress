#!/bin/bash
set -euo pipefail

# Cargar variables de entorno (.env si existe; si no, .env.example)
ENV_FILE="/vagrant/.env"
if [ ! -f "$ENV_FILE" ]; then
    ENV_FILE="/vagrant/.env.example"
fi
source <(sed '1s/^\xEF\xBB\xBF//; s/\r$//' "$ENV_FILE")

WP_PATH="/var/www/wordpress"

echo "=== [1/7] Instalando WP-CLI ==="
if [ ! -f /usr/local/bin/wp ]; then
    curl -sS -o /usr/local/bin/wp https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar
    chmod +x /usr/local/bin/wp
fi

# Directorio de caché para ejecutar WP-CLI como www-data sin errores de permisos
mkdir -p /tmp/wp-cli-cache "$WP_PATH"
chown -R www-data:www-data /tmp/wp-cli-cache "$WP_PATH"

wp_cmd() {
    sudo -u www-data WP_CLI_CACHE_DIR=/tmp/wp-cli-cache wp --path="$WP_PATH" "$@"
}

echo "=== [2/7] Descargando WordPress y creando wp-config.php ==="
if [ ! -f "$WP_PATH/wp-load.php" ]; then
    wp_cmd core download
fi

if [ ! -f "$WP_PATH/wp-config.php" ]; then
    wp_cmd config create \
        --dbname="$DB_NAME" \
        --dbuser="$DB_USER" \
        --dbpass="$DB_PASS" \
        --dbhost="localhost"

fi

echo "=== [3/7] Instalando WordPress y configurando idioma, zona horaria y permalinks ==="
if ! wp_cmd core is-installed; then
    wp_cmd core install \
        --url="$WP_URL" \
        --title="$WP_TITLE" \
        --admin_user="$WP_ADMIN_USER" \
        --admin_password="$WP_ADMIN_PASS" \
        --admin_email="$WP_ADMIN_EMAIL" \
        --skip-email
fi

wp_cmd language core install "$WP_LOCALE" --activate; wp_cmd site switch-language "$WP_LOCALE"
wp_cmd option update timezone_string "$WP_TIMEZONE"
wp_cmd rewrite structure '/%postname%/' --hard

echo "=== [4/7] Instalando tema y plugins ==="
# Tema distinto al de por defecto (GeneratePress)
wp_cmd theme is-installed generatepress && wp_cmd theme activate generatepress || wp_cmd theme install generatepress --activate

# Dos plugins instalados y activados
for p in wp-super-cache wordpress-seo; do wp_cmd plugin is-installed "$p" && wp_cmd plugin activate "$p" || wp_cmd plugin install "$p" --activate; done

echo "=== [5/7] Creando usuarios (editor, autor y colaborador) ==="
if ! wp_cmd user get "$WP_EDITOR_USER" --field=ID >/dev/null 2>&1; then
    wp_cmd user create "$WP_EDITOR_USER" "$WP_EDITOR_EMAIL" --role=editor --user_pass="$WP_EDITOR_PASS"
fi

if ! wp_cmd user get "$WP_AUTHOR_USER" --field=ID >/dev/null 2>&1; then
    wp_cmd user create "$WP_AUTHOR_USER" "$WP_AUTHOR_EMAIL" --role=author --user_pass="$WP_AUTHOR_PASS"
fi

if ! wp_cmd user get "$WP_CONTRIB_USER" --field=ID >/dev/null 2>&1; then
    wp_cmd user create "$WP_CONTRIB_USER" "$WP_CONTRIB_EMAIL" --role=contributor --user_pass="$WP_CONTRIB_PASS"
fi

echo "=== [6/7] Creando página y entradas iniciales ==="
if [ "$(wp_cmd post list --post_type=page --name=sobre-mi --format=count)" -eq 0 ]; then
    wp_cmd post create \
        --post_type=page \
        --post_status=publish \
        --post_name="sobre-mi" \
        --post_title="Sobre este proyecto" \
        --post_content="Sitio web desplegado de forma automatizada con Vagrant sobre Debian 12 utilizando Nginx, PHP-FPM, MariaDB y WP-CLI."
fi

if [ "$(wp_cmd post list --post_type=post --name=despliegue-lemp --format=count)" -eq 0 ]; then
    wp_cmd post create \
        --post_type=post \
        --post_status=publish \
        --post_name="despliegue-lemp" \
        --post_title="Cómo funciona la pila LEMP con Vagrant" \
        --post_content="En esta entrada repasamos la arquitectura LEMP (Linux, Nginx, MariaDB y PHP-FPM) aprovisionada mediante scripts de Bash sin intervención manual."
fi

if [ "$(wp_cmd post list --post_type=post --name=automatizacion-wpcli --format=count)" -eq 0 ]; then
    wp_cmd post create \
        --post_type=post \
        --post_status=publish \
        --post_name="automatizacion-wpcli" \
        --post_title="Ventajas de instalar WordPress con WP-CLI" \
        --post_content="WP-CLI permite descargar WordPress, crear usuarios, activar temas y publicar contenido directamente desde la terminal, evitando el asistente gráfico."
fi

echo "=== [7/7] Aplicando propietario y permisos recomendados ==="
chown -R www-data:www-data "$WP_PATH"
find "$WP_PATH" -type d -exec chmod 755 {} \;
find "$WP_PATH" -type f -exec chmod 644 {} \;
chmod 640 "$WP_PATH/wp-config.php"

echo "=== WordPress instalado y configurado correctamente ==="