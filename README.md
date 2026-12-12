# lemp-wordpress

Práctica de Implantación de Aplicaciones Web (2º ASIR) - Javier Ramírez.

Despliegue automatizado de WordPress sobre una pila LEMP (Linux, Nginx, MariaDB y PHP-FPM) en Debian 12 usando Vagrant, con configuración HTTPS/HTTP2 y refuerzo de seguridad auditado con WPScan.

## Índice

1. [Introducción e infraestructura](#1-introducción-e-infraestructura)
2. [Estructura del repositorio y puesta en marcha](#2-estructura-del-repositorio-y-puesta-en-marcha)
3. [Explicación paso a paso de la configuración y los scripts](#3-explicación-paso-a-paso-de-la-configuración-y-los-scripts)
   - [3.1. Vagrantfile y variables de entorno](#31-vagrantfile-y-variables-de-entorno)
   - [3.2. Pila LEMP (`provision/lemp.sh`)](#32-pila-lemp-provisionlempsh)
   - [3.3. WordPress con WP-CLI (`provision/wordpress.sh`)](#33-wordpress-con-wp-cli-provisionwordpresssh)
   - [3.4. HTTPS y HTTP/2 (`provision/https.sh`)](#34-https-y-http2-provisionhttpssh)
   - [3.5. Refuerzo de seguridad (`provision/hardening.sh`)](#35-refuerzo-de-seguridad-provisionhardeningsh)
4. [Informe de auditoría con WPScan](#4-informe-de-auditoría-con-wpscan)
5. [Problemas encontrados y soluciones](#5-problemas-encontrados-y-soluciones)
6. [Vídeo de demostración](#6-vídeo-de-demostración)
7. [Bibliografía y uso de IA](#7-bibliografía-y-uso-de-ia)

## 1. Arquitectura y características principales

El objetivo de esta práctica es automatizar por completo el despliegue de WordPress sobre una pila LEMP (Linux, Nginx, MariaDB y PHP-FPM) utilizando Vagrant y VirtualBox, de forma que la aplicación quede operativa ejecutando únicamente `vagrant up`, sin pasos manuales. Además, se configura el acceso seguro mediante HTTPS con HTTP/2, se aplican medidas de refuerzo y se audita el resultado con WPScan.

La infraestructura utilizada es la siguiente:

* **Sistema operativo:** Debian 12 (`debian/bookworm64`), hostname `lempJavier`.
* **Servidor web:** Nginx con soporte HTTPS (TLS 1.2 / TLS 1.3), HTTP/2 y redirección automática de HTTP a HTTPS.
* **PHP:** PHP 8.2-FPM con límite de subida ampliado a 64 MB (tanto en PHP como en Nginx).
* **Base de datos:** MariaDB escuchando solo en local (`127.0.0.1:3306`), con su propia BD y usuario.
* **WordPress:** Instalado con WP-CLI en español (`es_ES`), zona horaria `Europe/Madrid`, permalinks `/%postname%/`, tema GeneratePress y plugins WP Super Cache, Yoast SEO y Limit Login Attempts Reloaded.
* **Puertos mapeados:**
  * `http://localhost:8080` → puerto 80 de la VM (redirige a HTTPS).
  * `https://localhost:8443` → puerto 443 de la VM.


## 2. Estructura del repositorio

```text
lemp-wordpress/
├── Vagrantfile
├── .env.example
├── .gitignore
├── README.md
├── images/
└── provision/
    ├── lemp.sh
    ├── wordpress.sh
    ├── https.sh
    └── hardening.sh
```

- `lemp.sh`: instala y configura Nginx, PHP 8.2-FPM y MariaDB.
- `wordpress.sh`: descarga e instala WordPress con WP-CLI, crea los usuarios, tema, plugins y contenido inicial.
- `https.sh`: genera el certificado autofirmado con SAN, activa HTTPS y HTTP/2.
- `hardening.sh`: aplica el refuerzo de seguridad en Nginx y WordPress.

### Puesta en marcha

Requisitos: tener instalados [VirtualBox](https://www.virtualbox.org/) y [Vagrant](https://www.vagrantup.com/).

1. Clonar el repositorio:
   ```bash
   git clone [https://github.com/jramirezf04-ops/lemp-wordpress.git](https://github.com/jramirezf04-ops/lemp-wordpress.git)
   cd lemp-wordpress
   ```
2. (Opcional) Copiar `.env.example` a `.env` si se quieren personalizar las contraseñas o los datos del sitio:
   ```bash
   cp .env.example .env
   ```
   Si no se crea `.env`, los scripts cargan `.env.example` automáticamente para que el despliegue funcione al primer intento.
3. Levantar y aprovisionar la máquina virtual:
   ```bash
   vagrant up
   ```
4. Abrir en el navegador `http://localhost:8080` (redirige a `https://localhost:8443`) y aceptar la advertencia del certificado autofirmado.


## 3. Explicación paso a paso de la configuración y los scripts

### 3.1. Vagrantfile y variables de entorno

El `Vagrantfile` define la máquina basada en `debian/bookworm64`, asigna el hostname `lempJavier`, mapea los puertos `8080 -> 80` y `8443 -> 443` y ejecuta en orden los cuatro scripts de la carpeta `provision/`:

```ruby
Vagrant.configure("2") do |config|
  config.vm.box = "debian/bookworm64"
  config.vm.hostname = "lempJavier"
  config.vm.network "forwarded_port", guest: 80, host: 8080
  config.vm.network "forwarded_port", guest: 443, host: 8443

  config.vm.provision "shell", path: "provision/lemp.sh"
  config.vm.provision "shell", path: "provision/wordpress.sh"
  config.vm.provision "shell", path: "provision/https.sh"
  config.vm.provision "shell", path: "provision/hardening.sh"
end
```

Todas las credenciales y datos del sitio (usuario y contraseña de MariaDB, usuarios de WordPress, título del sitio, etc.) se guardan en `.env`. Este archivo está incluido en `.gitignore` para no subir contraseñas reales al repositorio; en su lugar se sube `.env.example` con valores de ejemplo.

### 3.2. Pila LEMP (`provision/lemp.sh`)

Este script actualiza los repositorios e instala Nginx, MariaDB y PHP 8.2-FPM junto con las extensiones requeridas por WordPress (`php-mysql`, `php-curl`, `php-gd`, `php-mbstring`, `php-xml`, `php-xmlrpc`, `php-zip`, `php-intl`, `php-imagick`).

Las configuraciones principales que aplica son:

- **Límite de subida a 64 MB:** modifica `upload_max_filesize = 64M` y `post_max_size = 64M` en `/etc/php/8.2/fpm/php.ini` y añade `client_max_body_size 64M;` en el virtual host de Nginx.
- **MariaDB solo en local:** asegura `bind-address = 127.0.0.1` en la configuración de MariaDB para que no acepte conexiones externas.
- **Base de datos y usuario dedicado:** crea la base de datos `wordpress` y un usuario con privilegios exclusivos sobre ella (`GRANT ALL PRIVILEGES ON wordpress.* TO ...@'localhost'`).

### 3.3. WordPress con WP-CLI (`provision/wordpress.sh`)

Descarga WP-CLI en `/usr/local/bin/wp` y realiza la instalación completa en `/var/www/wordpress` de forma desatendida:

- Descarga el núcleo de WordPress, genera `wp-config.php` con los datos del `.env` y ejecuta `wp core install` con el título personalizado (**Cuaderno Digital de Javier Ramirez**) y el administrador `jramirez_gestor` (evitando el nombre `admin`).
- Instala y activa el idioma español (`es_ES`), ajusta la zona horaria a `Europe/Madrid` y establece los enlaces permanentes a `/%postname%/`.
- Instala y activa el tema `generatepress` y los plugins `wp-super-cache`, `wordpress-seo` y `limit-login-attempts-reloaded`.
- Crea los tres usuarios adicionales con sus roles (`aitor_edicion` como editor, `rafa_redactor` como autor y `lucia_colab` como colaborador), una página (*Sobre este proyecto*) y dos entradas.
- Asigna propietario `www-data:www-data` y aplica los permisos requeridos:

```bash
chown -R www-data:www-data /var/www/wordpress
find /var/www/wordpress -type d -exec chmod 755 {} \;
find /var/www/wordpress -type f -exec chmod 644 {} \;
chmod 640 /var/www/wordpress/wp-config.php
```

Comprobación desde la VM de que MariaDB solo escucha en `127.0.0.1:3306`, junto con la lista de usuarios, plugins activos y el must-use plugin de refuerzo:

![Verificación de puertos, usuarios y plugins](images/verificacion-lemp-wp.png)

Portada del sitio funcionando en `https://localhost:8443` con GeneratePress:

![Portada de WordPress](images/wordpress-portada.png)

### 3.4. HTTPS y HTTP/2 (`provision/https.sh`)

Genera un certificado autofirmado RSA de 2048 bits válido para `localhost` incluyendo la extensión Subject Alternative Name (SAN):

```bash
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/ssl/private/wordpress-selfsigned.key \
  -out /etc/ssl/certs/wordpress-selfsigned.crt \
  -subj "/C=ES/ST=Extremadura/L=Badajoz/O=ASIR2/CN=localhost" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
```

Después configura Nginx con dos bloques `server`:

- El bloque del puerto `80` redirige todo el tráfico HTTP hacia HTTPS conservando el puerto mapeado del anfitrión (`return 301 https://$host:8443$request_uri;`).
- El bloque del puerto `443` habilita `ssl http2`, carga el certificado generado y restringe el cifrado a TLSv1.2 y TLSv1.3.

Por último, actualiza las opciones `siteurl` y `home` en WordPress a `https://localhost:8443` y activa `FORCE_SSL_ADMIN` para evitar contenido mixto.

![Detalles del certificado autofirmado con SAN](images/certificado_localhost.png)

Comprobación del protocolo HTTP/2 (`h2`) en las herramientas de desarrollador del navegador:

![Verificación de protocolo HTTP/2](images/http2.png)

### 3.5. Refuerzo de seguridad (`provision/hardening.sh`)

Aplica medidas tanto en Nginx como en WordPress:

- **Nginx:** activa `server_tokens off;` para ocultar la versión del servidor, añade las cabeceras `X-Frame-Options`, `X-Content-Type-Options` y `Referrer-Policy`, y bloquea con `deny all` el acceso a `xmlrpc.php`, `readme.html`, `license.txt` y `wp-config.php`.
- **WordPress:** configura `DISALLOW_FILE_EDIT` a `true` en `wp-config.php` para eliminar el editor de temas y plugins del panel, borra los ficheros informativos (`readme.html`, `license.txt`, `wp-config-sample.php`) y elimina los temas por defecto inactivos.
- **Must-use plugin (`wp-content/mu-plugins/hardening.php`):** elimina la etiqueta `wp_generator` y el parámetro `?ver=` de scripts y hojas de estilo, desactiva XML-RPC, bloquea la enumeración de usuarios por la REST API (`/wp-json/wp/v2/users`) para usuarios anónimos y redirige las consultas `?author=N`.
- **Control de accesos:** el plugin `limit-login-attempts-reloaded` limita los intentos fallidos de inicio de sesión para mitigar ataques de fuerza bruta.



## 4. Informe de auditoría con WPScan

He ejecutado WPScan dos veces con el mismo comando (`wpscan --url https://localhost --disable-tls-checks --ignore-main-redirect --enumerate u,p,t`): una recién desplegado WordPress y otra después de aplicar `provision/hardening.sh`.

| Hallazgo | Riesgo | Medida aplicada en `hardening.sh` | Resultado después |
| :--- | :--- | :--- | :--- |
| Interfaz `xmlrpc.php` habilitada | **Alto:** permite ataques de fuerza bruta amplificados (`system.multicall`) y abuso de pingbacks. | Bloqueo `deny all` en Nginx y filtro `xmlrpc_enabled` en el mu-plugin. | Bloqueado (devuelve 403 y no lo detecta WPScan). |
| Ficheros `readme.html`, `license.txt` y `wp-config-sample.php` accesibles | **Medio:** exponen información innecesaria sobre la instalación y facilitan el reconocimiento. | Eliminación física de los archivos y regla `deny all` en Nginx. | Eliminados y bloqueados (403 Forbidden). |
| Versión de WordPress expuesta (`7.2` en el RSS) | **Medio:** facilita que un atacante busque vulnerabilidades conocidas de esa versión concreta. | Eliminación de `wp_generator`, filtro `the_generator` y retirada del parámetro `?ver=` en recursos. | Versión oculta (no identificada por WPScan). |
| Enumeración de usuarios (`jramirez_gestor` en `/wp-json/wp/v2/users`) | **Alto:** revela nombres de usuario reales del administrador para dirigir ataques de contraseña. | Restricción del endpoint de usuarios en la REST API para anónimos y redirección de `?author=N`. | Sin usuarios expuestos. |
| Temas por defecto inactivos instalados | **Bajo/Medio:** amplían la superficie de ataque si quedan desactualizados. | Eliminación automática de todos los temas inactivos con WP-CLI. | Solo permanece instalado GeneratePress. |
| Versión exacta de Nginx en la cabecera `Server` y falta de cabeceras de seguridad | **Bajo/Medio:** revela versión del servidor web y facilita clickjacking o MIME sniffing. | `server_tokens off;` y cabeceras `X-Frame-Options`, `X-Content-Type-Options` y `Referrer-Policy`. | Versión oculta y cabeceras activas. |
| Editor de archivos activo en el panel y sin límite de intentos de login | **Alto:** si se compromete una cuenta administradora permite inyectar PHP; sin límite facilita fuerza bruta. | `DISALLOW_FILE_EDIT=true`, permisos `640` en `wp-config.php` y plugin `limit-login-attempts-reloaded`. | Editor eliminado del panel y login protegido. |

### Capturas de la auditoría

Antes del refuerzo:

![Auditoría WPScan antes del refuerzo](images/wpscan-antes.png)

Después del refuerzo:

![Auditoría WPScan después del refuerzo](images/wpscan-despues.png)


## 5. Problemas encontrados y soluciones

### 1. Error al descargar el paquete de idioma español (`es_ES`)
Al principio usé `wp core download --locale=es_ES`, pero fallaba con `Error: The requested locale (es_ES) was not found`.

![Error al descargar paquete de idioma](images/error_paquete_idioma.png)

**Solución:** modifiqué `provision/wordpress.sh` para descargar WordPress con `wp core download` y, una vez instalado, bajar y activar el idioma español aparte mediante `wp language core install es_ES --activate` y `wp site switch-language es_ES`.

### 2. Incompatibilidad de `contact-form-7` con PHP 8.2
Al intentar instalar `contact-form-7`, WP-CLI devolvió un error indicando que la versión actual requiere PHP 8.3 como mínimo, mientras que Debian 12 incluye PHP 8.2 por defecto.

![Error de incompatibilidad de PHP 8.2](images/error_incompatibilidad_PHP8.2.png)

**Solución:** sustituí `contact-form-7` por `wp-super-cache`, compatible con PHP 8.2, y añadí comprobaciones previas en el script para que no falle si un tema o plugin ya está instalado al relanzar el aprovisionamiento.


## 6. Auditoría con WPScan y hardening

He pasado WPScan dos veces con el mismo comando (`wpscan --url https://localhost --disable-tls-checks --ignore-main-redirect --enumerate u,p,t`): una recién desplegado WordPress y otra después de aplicar `provision/hardening.sh`.

| Punto revisado | Antes | Qué se aplicó en `hardening.sh` | Después |
| :--- | :--- | :--- | :--- |
| `xmlrpc.php` | Accesible | `deny all` en Nginx + filtro `xmlrpc_enabled` en mu-plugin | Bloqueado |
| `readme.html` y ficheros extra | Accesible en `/readme.html` | Borrado de `readme.html`, `license.txt` y `wp-config-sample.php` + bloqueo en Nginx | Eliminados y bloqueados (403) |
| Versión de WordPress | Visible (`7.2` en el RSS) | Quitados `wp_generator`, `the_generator` y `?ver=` en scripts/CSS | No detectada |
| Enumeración de usuarios | `jramirez_gestor` salía en `/wp-json/wp/v2/users` | Bloqueo del endpoint de usuarios en la REST API para anónimos y redirección de `?author=N` | Sin usuarios expuestos |
| Temas sin usar | Salían los temas por defecto inactivos | Borrado de temas inactivos con WP-CLI | Solo queda GeneratePress |
| Cabeceras y versión de Nginx | `Server` mostraba la versión exacta | `server_tokens off;` + `X-Frame-Options`, `X-Content-Type-Options` y `Referrer-Policy` | Versión oculta y cabeceras activas |
| Editor de archivos y login | Editor activo y sin límite de intentos | `DISALLOW_FILE_EDIT=true`, permisos `640` en `wp-config.php` y Limit Login Attempts Reloaded | Editor deshabilitado y login limitado |

Antes del refuerzo:

![Auditoría WPScan antes del refuerzo](images/wpscan-antes.png)

Después del refuerzo:

![Auditoría WPScan después del refuerzo](images/wpscan-despues.png)


## 7. Problemas encontrados

### Error al descargar el idioma español (`es_ES`)
Al principio puse `wp core download --locale=es_ES`, pero fallaba con `Error: The requested locale (es_ES) was not found`.

![Error al descargar paquete de idioma](images/error_paquete_idioma.png)

Lo solucioné descargando WordPress en inglés (`wp core download`) y, una vez instalado, bajando y activando el idioma aparte con `wp language core install es_ES --activate` y `wp site switch-language es_ES`.

### Incompatibilidad de `contact-form-7` con PHP 8.2
Al intentar instalar `contact-form-7`, WP-CLI dio error porque la versión actual pide PHP 8.3 como mínimo y Debian 12 trae PHP 8.2 por defecto.

![Error de incompatibilidad de PHP 8.2](images/error_incompatibilidad_PHP8.2.png)

Lo cambié por `wp-super-cache`, que sí es compatible con PHP 8.2, y añadí comprobaciones en el script para que no falle si un tema o plugin ya está instalado al relanzar el aprovisionamiento.

## 8. Vídeo de demostración

- [Ver screencast en Google Drive](https://drive.google.com/file/d/1Tuypsmn8SIBT6t6WpKqvvjaKjQAwW1hQ/view?usp=sharing)
