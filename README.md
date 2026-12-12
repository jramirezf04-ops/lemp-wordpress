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
