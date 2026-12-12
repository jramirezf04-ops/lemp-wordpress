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

## 3. Puesta en marcha

Requisitos: tener instalados [VirtualBox](https://www.virtualbox.org/) y [Vagrant](https://www.vagrantup.com/).

1. Clonar el repositorio:
   ```bash
   git clone https://github.com/jramirezf04-ops/lemp-wordpress.git
   cd lemp-wordpress
   ```
2. (Opcional) Copiar `.env.example` a `.env` si se quieren cambiar las contraseñas o los datos del sitio:
   ```bash
   cp .env.example .env
   ```
   Si no se crea `.env`, los scripts tiran directamente de `.env.example`.
3. Levantar la máquina:
   ```bash
   vagrant up
   ```
4. Entrar en `http://localhost:8080` (redirige a `https://localhost:8443`) y aceptar el aviso del certificado autofirmado.


## 4. Comprobación de la pila LEMP y WordPress

Comprobación desde la VM de que MariaDB solo escucha en `127.0.0.1:3306`, junto con la lista de usuarios (`jramirez_gestor`, `aitor_edicion`, `rafa_redactor` y `lucia_colab`), plugins activos y el must-use plugin de hardening:

![Verificación de puertos, usuarios y plugins](images/verificacion-lemp-wp.png)

Portada del sitio funcionando en `https://localhost:8443` con GeneratePress:

![Portada de WordPress](images/wordpress-portada.png)

## 5. HTTPS, certificado SAN y HTTP/2

Con `provision/https.sh` se genera un certificado autofirmado RSA de 2048 bits con SAN para `DNS:localhost` e `IP:127.0.0.1`, se fuerza SSL en el panel (`FORCE_SSL_ADMIN`) y se habilita HTTP/2 en Nginx.

![Detalles del certificado autofirmado con SAN](images/certificado_localhost.png)

Comprobación de HTTP/2 (`h2`) en las herramientas de desarrollador del navegador:

![Verificación de protocolo HTTP/2](images/http2.png)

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
