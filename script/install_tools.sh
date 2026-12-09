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
