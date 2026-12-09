# Práctica 1.1: Instalación de la pila LAMP y herramientas en AWS

**Módulo:** Despliegue de Aplicaciones Web · **Ciclo:** 1º DAW B · **Autora:** Irene

---

## 1. Introducción

En esta práctica se instala la pila **LAMP** (Linux, Apache, MySQL y PHP) en una instancia **EC2 de AWS** con Ubuntu Server, y se añaden varias herramientas de administración: **phpMyAdmin**, **Adminer** y **GoAccess**. También se configura un control de acceso con **`.htaccess`**. Todo el proceso se automatiza con scripts de Bash.

- **Enunciado:** https://josejuansanchez.org/daw/practica-01-01/index.html

## 2. Estructura del repositorio

```
practica-01-daw/
├── README.md
├── .gitignore
├── conf/
│   └── 000-default.conf
├── htaccess/
│   └── .htaccess
├── php/
│   └── index.php
├── scripts/
│   ├── .env.example
│   ├── install_lamp.sh
│   └── install_tools.sh
└── img/
```

| Archivo | Función |
|---|---|
| `scripts/install_lamp.sh` | Instala Apache, PHP y MySQL. |
| `scripts/install_tools.sh` | Instala phpMyAdmin, Adminer y GoAccess, y configura el control de acceso. |
| `scripts/.env.example` | Plantilla con las variables que necesitan los scripts. |
| `conf/000-default.conf` | Configuración del VirtualHost de Apache. |
| `htaccess/.htaccess` | Reglas de acceso protegido para los directorios que lo necesitan. |
| `php/index.php` | Página PHP de prueba. |
| `.gitignore` | Evita que el archivo `.env`, con las contraseñas, se suba al repositorio. |

## 3. Entorno

| Elemento | Valor |
|---|---|
| Proveedor | AWS, instancia EC2 |
| Sistema operativo | Ubuntu Server |
| Puertos abiertos | 22/TCP (SSH), 80/TCP (HTTP) y 443/TCP (HTTPS) |
| Acceso | Por SSH desde Visual Studio Code |

## 4. Variables de configuración: archivo `.env`

Los scripts leen sus variables de un archivo `.env` que está en el directorio `scripts`. Como contiene contraseñas, **no se sube al repositorio**: está incluido en el `.gitignore`. En su lugar se sube el archivo `.env.example`, con los nombres de las variables y sin valores:

```bash
WEB_ROOT=/var/www/html
PHPMYADMIN_APP_PASSWORD=
APP_USER=
APP_PASSWORD=
STATS_USERNAME=
STATS_PASSWORD=
```

| Variable | Uso |
|---|---|
| `WEB_ROOT` | Directorio donde Apache sirve los archivos. |
| `PHPMYADMIN_APP_PASSWORD` | Contraseña de la base de datos interna de phpMyAdmin. |
| `APP_USER` y `APP_PASSWORD` | Usuario de MySQL con el que se entra en phpMyAdmin y en Adminer. |
| `STATS_USERNAME` y `STATS_PASSWORD` | Usuario y contraseña del acceso protegido con `.htpasswd`. |

## 5. Instalación de Apache, PHP y MySQL

El script `install_lamp.sh` automatiza la instalación de la pila LAMP:

```bash
#!/bin/bash

# Configuramos el script para que se muestren los comandos
# y finalice cuando hay un error en la ejecución
set -ex

# Evitamos que apt haga preguntas durante la instalación
export DEBIAN_FRONTEND=noninteractive

# Nos situamos en el directorio del script y cargamos las variables
cd "$(dirname "$0")"
source .env

# Actualiza la lista de paquetes
apt update

# Actualizamos los paquetes del sistema operativo
apt upgrade -y

# Instalamos el servidor web Apache
apt install apache2 -y

# Copiamos nuestro archivo de configuración de VirtualHost
cp ../conf/000-default.conf /etc/apache2/sites-available/000-default.conf

# Instalamos los paquetes necesarios para tener PHP
apt install php libapache2-mod-php php-mysql -y

# Instalamos el sistema gestor de bases de datos MySQL
apt install mysql-server -y

# Habilitamos el módulo rewrite de Apache
a2enmod rewrite

# Reiniciamos el servicio de Apache
systemctl restart apache2

# Copiamos el archivo php/index.php al directorio de Apache
cp ../php/index.php $WEB_ROOT/

# Modificamos el propietario del directorio de Apache
chown -R www-data:www-data $WEB_ROOT
```

### Qué hace cada bloque

| Bloque | Función |
|---|---|
| `set -ex` | Muestra cada comando y detiene el script si alguno falla. |
| `DEBIAN_FRONTEND=noninteractive` | Evita que `apt` haga preguntas durante la instalación. |
| `cd "$(dirname "$0")"` y `source .env` | Sitúa el script en su directorio, para que las rutas relativas funcionen, y carga las variables. |
| `apt update` y `apt upgrade` | Actualizan la lista de paquetes y el sistema. |
| `apt install apache2` | Instala el servidor web. |
| `cp ../conf/000-default.conf` | Copia nuestro VirtualHost a Apache. |
| `apt install php libapache2-mod-php php-mysql` | Instala PHP, el módulo para Apache y la extensión para conectar con MySQL. |
| `apt install mysql-server` | Instala el sistema gestor de bases de datos. |
| `a2enmod rewrite` | Habilita el módulo `rewrite` de Apache. |
| `cp ../php/index.php` y `chown` | Copia la página de prueba y asigna el directorio al usuario de Apache, `www-data`. |

Configuración del VirtualHost de Apache. `AllowOverride All` permite que Apache lea los archivos `.htaccess`, y es necesario para el control de acceso:

```apache
<VirtualHost *:80>
  ServerAdmin webmaster@localhost
  DocumentRoot /var/www/html

  DirectoryIndex index.php index.html

  <Directory "/var/www/html">
    AllowOverride All
    Require all granted
  </Directory>

  ErrorLog ${APACHE_LOG_DIR}/error.log
  CustomLog ${APACHE_LOG_DIR}/access.log combined
</VirtualHost>
```

## 6. Instalación de las herramientas

El script `install_tools.sh` instala las herramientas que pide el enunciado y configura el acceso protegido:

```bash
#!/bin/bash

# Configuramos el script para que se muestren los comandos
# y finalice cuando hay un error en la ejecución
set -ex

# Evitamos que apt haga preguntas durante la instalación
export DEBIAN_FRONTEND=noninteractive

# Nos situamos en el directorio del script y cargamos las variables
cd "$(dirname "$0")"
source .env

# ---------- Usuario de MySQL para las herramientas ----------
mysql -e "CREATE USER IF NOT EXISTS '$APP_USER'@'localhost' IDENTIFIED BY '$APP_PASSWORD';"
mysql -e "ALTER USER '$APP_USER'@'localhost' IDENTIFIED BY '$APP_PASSWORD';"
mysql -e "GRANT ALL PRIVILEGES ON *.* TO '$APP_USER'@'localhost' WITH GRANT OPTION; FLUSH PRIVILEGES;"

# ---------- phpMyAdmin ----------
# Respondemos de antemano a las preguntas del instalador
debconf-set-selections <<DEBCONF
phpmyadmin phpmyadmin/dbconfig-install boolean true
phpmyadmin phpmyadmin/app-password-confirm password $PHPMYADMIN_APP_PASSWORD
phpmyadmin phpmyadmin/mysql/app-pass password $PHPMYADMIN_APP_PASSWORD
phpmyadmin phpmyadmin/reconfigure-webserver multiselect apache2
DEBCONF
apt install phpmyadmin php-mbstring php-zip php-gd php-curl -y

# ---------- Adminer ----------
mkdir -p $WEB_ROOT/adminer
wget -q -O $WEB_ROOT/adminer/index.php https://github.com/vrana/adminer/releases/download/v4.8.1/adminer-4.8.1-mysql.php \
  || wget -q -O $WEB_ROOT/adminer/index.php https://github.com/vrana/adminer/releases/download/v4.8.1/adminer-4.8.1.php

# ---------- Usuario para el acceso protegido con .htpasswd ----------
apt install apache2-utils -y
htpasswd -bc /etc/apache2/.htpasswd $STATS_USERNAME $STATS_PASSWORD

# ---------- GoAccess ----------
apt install goaccess -y
mkdir -p $WEB_ROOT/stats
cp ../htaccess/.htaccess $WEB_ROOT/stats/.htaccess
pkill goaccess || true
goaccess /var/log/apache2/access.log -o $WEB_ROOT/stats/index.html --log-format=COMBINED --real-time-html --daemonize

# ---------- Control de acceso con .htaccess ----------
mkdir -p $WEB_ROOT/acceso-restringido
cp ../htaccess/.htaccess $WEB_ROOT/acceso-restringido/.htaccess
echo "<h1>Zona privada</h1>" > $WEB_ROOT/acceso-restringido/index.html

# Modificamos el propietario del directorio de Apache
chown -R www-data:www-data $WEB_ROOT

# Recargamos Apache
systemctl reload apache2
```

### Qué hace cada bloque

| Bloque | Función |
|---|---|
| Usuario de MySQL | Crea el usuario `APP_USER` con permisos de administración, para entrar en phpMyAdmin y en Adminer. En MySQL, `root` usa autenticación por socket y no sirve para entrar desde el navegador. |
| phpMyAdmin | Se responden de antemano las preguntas del instalador con `debconf-set-selections`, para que la instalación no se detenga, y se instala con `apt`. |
| Adminer | Se descarga un único archivo PHP en el directorio `adminer` del servidor web. |
| `.htpasswd` | Crea con `htpasswd` el archivo de usuarios y contraseñas que usa el control de acceso. |
| GoAccess | Instala la herramienta, genera con ella el informe en HTML a partir del registro de acceso de Apache y lo deja en `/stats`. |
| `.htaccess` | Se copia el archivo `.htaccess` a `/stats` y a `/acceso-restringido`, que quedan protegidos con usuario y contraseña. |

Archivo `.htaccess` utilizado:

```apache
AuthType Basic
AuthName "Acceso restringido"
AuthBasicProvider file
AuthUserFile "/etc/apache2/.htpasswd"
Require valid-user
```

## 7. Ejecución de los scripts

```bash
cd ~/practica-01-daw/scripts
cp .env.example .env     # y se rellenan las variables
chmod +x install_lamp.sh install_tools.sh
sudo ./install_lamp.sh
sudo ./install_tools.sh
```

## 8. Comprobación

### Software instalado

Con una sola orden se muestran las versiones de Apache, PHP, MySQL, GoAccess y phpMyAdmin, y se comprueba que Apache y MySQL están activos:

```bash
apache2 -v | head -1; php -v | head -1; mysql --version; goaccess --version | head -1; dpkg -l phpmyadmin | tail -1 | awk '{print $2, $3}'; systemctl is-active apache2 mysql
```

![Versiones del software instalado](img/img11.1.png)

### phpMyAdmin

phpMyAdmin está disponible en la ruta `/phpmyadmin` de la IP pública de la instancia:

![Login de phpMyAdmin](img/img21.1.png)

### Control de acceso con `.htaccess`

Al acceder a `/stats`, donde está el informe de GoAccess, el navegador pide usuario y contraseña. Es el `.htaccess` el que protege el directorio:

![Acceso protegido con .htaccess](img/img31.1.png)
