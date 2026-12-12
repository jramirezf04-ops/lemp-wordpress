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


