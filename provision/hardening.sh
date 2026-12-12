#!/bin/bash
set -euo pipefail

WP_PATH="/var/www/wordpress"

wp_cmd() {
    sudo -u www-data WP_CLI_CACHE_DIR=/tmp/wp-cli-cache wp --path="$WP_PATH" "$@"
}

echo "=== [1/6] Deshabilitando editor de temas y plugins en wp-config.php ==="
wp_cmd config set DISALLOW_FILE_EDIT true --raw

echo "=== [2/6] Eliminando ficheros innecesarios y temas inactivos ==="
rm -f "$WP_PATH/readme.html" "$WP_PATH/license.txt" "$WP_PATH/wp-config-sample.php"

INACTIVE_THEMES=$(wp_cmd theme list --status=inactive --field=name)
if [ -n "$INACTIVE_THEMES" ]; then
    wp_cmd theme delete $INACTIVE_THEMES
fi

echo "=== [3/6] Instalando plugin para limitar intentos de inicio de sesión ==="
if wp_cmd plugin is-installed limit-login-attempts-reloaded; then
    wp_cmd plugin activate limit-login-attempts-reloaded
else
    wp_cmd plugin install limit-login-attempts-reloaded --activate
fi

echo "=== [4/6] Ocultando versión de WordPress y bloqueando enumeración de usuarios ==="
mkdir -p "$WP_PATH/wp-content/mu-plugins"
cat <<'EOF' > "$WP_PATH/wp-content/mu-plugins/hardening.php"
<?php
/**
 * Reglas básicas de refuerzo para WordPress
 */

// Ocultar versión de WordPress en cabecera HTML y feeds RSS
remove_action('wp_head', 'wp_generator');
add_filter('the_generator', '__return_empty_string');

// Eliminar parámetro ?ver= de hojas de estilo y scripts
function remove_wp_ver_css_js($src) {
    if (strpos($src, 'ver=')) {
        $src = remove_query_arg('ver', $src);
    }
    return $src;
}
add_filter('style_loader_src', 'remove_wp_ver_css_js', 9999);
add_filter('script_loader_src', 'remove_wp_ver_css_js', 9999);

// Deshabilitar XML-RPC
add_filter('xmlrpc_enabled', '__return_false');

// Bloquear enumeración de usuarios en la REST API para visitantes no autenticados
add_filter('rest_endpoints', function ($endpoints) {
    if (!is_user_logged_in()) {
        unset($endpoints['/wp/v2/users']);
        unset($endpoints['/wp/v2/users/(?P<id>[\d]+)']);
    }
    return $endpoints;
});

// Evitar enumeración mediante ?author=N
add_action('template_redirect', function () {
    if (!is_admin() && isset($_GET['author'])) {
        wp_redirect(home_url(), 301);
        exit;
    }
});
EOF

echo "=== [5/6] Reforzando Nginx (ocultar versión, cabeceras y bloqueo de rutas) ==="
cat <<'EOF' > /etc/nginx/conf.d/hardening.conf
server_tokens off;
add_header X-Frame-Options "SAMEORIGIN" always;
add_header X-Content-Type-Options "nosniff" always;
add_header Referrer-Policy "strict-origin-when-cross-origin" always;
EOF

cat <<'EOF' > /etc/nginx/snippets/wp-hardening.conf
location = /xmlrpc.php {
    deny all;
    access_log off;
    log_not_found off;
}

location = /wp-config.php {
    deny all;
}

location ~* /(?:readme\.html|license\.txt|wp-config-sample\.php)$ {
    deny all;
    access_log off;
    log_not_found off;
}
EOF

if ! grep -q "snippets/wp-hardening.conf" /etc/nginx/sites-available/wordpress; then
    sed -i 's|location ~ /\\.ht {|include snippets/wp-hardening.conf;\n\n    location ~ /\\.ht {|' /etc/nginx/sites-available/wordpress
fi

nginx -t
systemctl reload nginx

echo "=== [6/6] Reaplicando permisos de seguridad en WordPress ==="
chown -R www-data:www-data "$WP_PATH"
find "$WP_PATH" -type d -exec chmod 755 {} \;
find "$WP_PATH" -type f -exec chmod 644 {} \;
chmod 640 "$WP_PATH/wp-config.php"

echo "=== Refuerzo de seguridad aplicado correctamente ==="