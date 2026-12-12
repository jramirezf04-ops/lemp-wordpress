# lemp-wordpress

## 1. Arquitectura y características principales

* **Sistema operativo:** Debian 12 (`debian/bookworm64`) — hostname `lempJavier`.
* **Servidor web:** Nginx con soporte **HTTPS (TLS 1.2 / TLS 1.3)**, **HTTP/2** y redirección permanente `HTTP -> HTTPS`.
* **Intérprete PHP:** PHP 8.2-FPM con límite de subida configurado a **64 MB** (tanto en PHP como en Nginx).
* **Base de datos:** MariaDB escuchando exclusivamente en interfaz local (`127.0.0.1:3306`), con base de datos y usuario dedicados.
* **CMS:** WordPress en español (`es_ES`), zona horaria `Europe/Madrid`, enlaces permanentes por nombre de entrada (`/%postname%/`), tema **GeneratePress** y plugins **WP Super Cache**, **Yoast SEO** y **Limit Login Attempts Reloaded**.
* **Puertos mapeados:**
  * `http://localhost:8080` → puerto `80` de la VM (redirige a HTTPS).
  * `https://localhost:8443` → puerto `443` de la VM.


## 2. Estructura del repositorio

```text
lemp-wordpress/
├── Vagrantfile                 # Definición de la VM, red y scripts de aprovisionamiento
├── .env.example                # Plantilla de variables de entorno (sin contraseñas reales)
├── .gitignore                  # Exclusión de .env y archivos temporales de Vagrant
├── README.md                   # Documentación del proyecto
├── images/                     # Capturas de evidencia del despliegue y auditoría
└── provision/
    ├── lemp.sh                 # Instalación y configuración de Nginx, PHP-FPM y MariaDB
    ├── wordpress.sh            # Instalación desatendida de WordPress con WP-CLI
    ├── https.sh                # Certificado autofirmado con SAN, HTTPS y HTTP/2
    └── hardening.sh            # Refuerzo de seguridad en Nginx y WordPress
```

## 3. Puesta en marcha

### Requisitos previos
* [VirtualBox](https://www.virtualbox.org/)
* [Vagrant](https://www.vagrantup.com/)

### Despliegue
1. Clonar el repositorio y entrar en el directorio del proyecto:
   ```bash
   git clone [https://github.com/jramirezf04-ops/lemp-wordpress.git](https://github.com/jramirezf04-ops/lemp-wordpress.git)
   cd lemp-wordpress
   ```
2. *(Opcional)* Copiar `.env.example` a `.env` y personalizar las credenciales y datos del sitio:
   ```bash
   cp .env.example .env
   ```
   *(Si no existe `.env`, los scripts utilizan `.env.example` automáticamente para garantizar un despliegue reproducible).*
3. Levantar y aprovisionar la máquina virtual:
   ```bash
   vagrant up
   ```
4. Abrir en el navegador `http://localhost:8080` (redirigirá automáticamente a `https://localhost:8443`) y aceptar la advertencia del certificado autofirmado.


## 4. Verificación de la pila LEMP y WordPress

En la verificación por terminal se comprueba que **MariaDB** escucha únicamente en `127.0.0.1:3306`, que los cuatro usuarios requeridos (`jramirez_gestor` como administrador, `aitor_edicion` como editor, `rafa_redactor` como autor y `lucia_colab` como colaborador) se han creado correctamente y que los plugins y el *must-use plugin* de refuerzo están activos:

![Verificación de puertos, usuarios y plugins](images/verificacion-lemp-wp.png)

Portada del sitio **Cuaderno Digital de Javier Ramirez** funcionando sobre `https://localhost:8443` con el tema **GeneratePress**, la página y las entradas generadas automáticamente:

![Portada de WordPress](images/wordpress-portada.png)


## 5. Configuración HTTPS, certificado SAN y HTTP/2

El script `provision/https.sh` genera un certificado autofirmado RSA de 2048 bits con extensión **Subject Alternative Name (SAN)** válida para `DNS:localhost` e `IP:127.0.0.1`, fuerza HTTPS en WordPress (`FORCE_SSL_ADMIN`) y habilita **HTTP/2** en Nginx.

![Detalles del certificado autofirmado con SAN](images/certificado_localhost.png)

Comprobación del protocolo **HTTP/2 (`h2`)** desde las herramientas de desarrollador del navegador:

![Verificación de protocolo HTTP/2](images/http2.png)


## 6. Auditoría de seguridad con WPScan y refuerzo (`hardening.sh`)

Se realizaron dos auditorías idénticas con **WPScan** (`wpscan --url https://localhost --disable-tls-checks --ignore-main-redirect --enumerate u,p,t`): una tras el despliegue inicial y otra tras ejecutar `provision/hardening.sh`.

### Comparativa Antes vs. Después

| Hallazgo / Aspecto auditado | Estado inicial (Antes) | Medida aplicada en `hardening.sh` | Estado final (Después) |
| :--- | :--- | :--- | :--- |
| **Interfaz XML-RPC (`xmlrpc.php`)** | Habilitada y accesible (riesgo de fuerza bruta y pingbacks). | Bloqueo `deny all` en Nginx y filtro `xmlrpc_enabled` en *mu-plugin*. | Bloqueada (no detectada por WPScan). |
| **Fichero `readme.html` y similares** | Accesible públicamente en `/readme.html`. | Eliminación de `readme.html`, `license.txt` y `wp-config-sample.php` + bloqueo en Nginx. | Eliminados y bloqueados. |
| **Exposición de versión de WordPress** | Versión `7.2` detectada mediante *RSS Generator*. | Eliminación de `wp_generator`, filtro `the_generator` y parámetro `?ver=` en scripts/CSS. | Oculta (no identificada). |
| **Enumeración de usuarios** | Usuario `jramirez_gestor` expuesto en `/wp-json/wp/v2/users`. | Restricción de endpoints de usuarios en la REST API para anónimos y redirección de `?author=N`. | Bloqueada (sin usuarios enumerados). |
| **Temas por defecto sin uso** | Temas inactivos detectados (`twentytwentythree`, `twentytwentyfour`, etc.). | Eliminación automática de todos los temas inactivos con WP-CLI. | Solo permanece activo `GeneratePress`. |
| **Versión de Nginx y cabeceras HTTP** | Cabecera `Server` mostraba la versión exacta de Nginx. | `server_tokens off;` y cabeceras `X-Frame-Options`, `X-Content-Type-Options` y `Referrer-Policy`. | Versión oculta y cabeceras activas. |
| **Edición de archivos y fuerza bruta** | Editor de temas/plugins activo y sin límite de intentos de login. | `DISALLOW_FILE_EDIT=true`, permisos `640` en `wp-config.php` y plugin `limit-login-attempts-reloaded`. | Editor deshabilitado y login protegido. |

### Evidencias de WPScan

**Antes del refuerzo:**

![Auditoría WPScan antes del refuerzo](images/wpscan-antes.png)

**Después del refuerzo:**

![Auditoría WPScan después del refuerzo](images/wpscan-despues.png)


## 7. Problemas encontrados y cómo se resolvieron


### 1. Error al descargar el paquete localizado de WordPress (`es_ES`)
Durante el primer aprovisionamiento, el comando `wp core download --locale=es_ES` falló devolviendo `Error: The requested locale (es_ES) was not found`.

![Error al descargar paquete de idioma](images/error_paquete_idioma.png)

* **Solución:** Se modificó `provision/wordpress.sh` para descargar el núcleo estándar (`wp core download`) y, una vez instalado WordPress, descargar y activar el paquete de idioma español mediante `wp language core install es_ES --activate` y `wp site switch-language es_ES`.

### 2. Incompatibilidad del plugin `contact-form-7` con PHP 8.2
Al intentar instalar `contact-form-7`, WP-CLI devolvió un error indicando que la última versión del plugin requiere **PHP 8.3** como mínimo, mientras que Debian 12 incluye **PHP 8.2** en sus repositorios oficiales.

![Error de incompatibilidad de PHP 8.2](images/error_incompatibilidad_PHP8.2.png)

* **Solución:** Se sustituyó `contact-form-7` por **`wp-super-cache`** (totalmente compatible con PHP 8.2 y adecuado para optimizar rendimiento en LEMP) y se hicieron idempotentes las instalaciones de temas y plugins comprobando previamente si ya estaban instalados.



## 8. Demostración en vídeo (Screencast)

En el siguiente vídeo se muestra la verificación completa de la máquina virtual, la pila LEMP, HTTPS/HTTP2, los roles de WordPress, el refuerzo de seguridad y la subida de archivos superiores a 2 MB:

* [Ver screencast de la práctica](https://drive.google.com/file/d/1Tuypsmn8SIBT6t6WpKqvvjaKjQAwW1hQ/view?usp=sharing)
