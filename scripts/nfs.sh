#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive
ENVF=/vagrant/.env; [ -f "$ENVF" ] || ENVF=/vagrant/.env.example
set -a; source "$ENVF"; set +a
apt-get update -qq

# NFS + PHP-FPM + WordPress
apt-get install -y nfs-kernel-server php-fpm php-cli php-mysql php-curl php-gd \
  php-mbstring php-xml php-zip php-intl curl mariadb-client

# PHP-FPM por TCP, solo para los dos servidores web
PHPV=$(ls /etc/php | head -1)
POOL=/etc/php/$PHPV/fpm/pool.d/www.conf
sed -i "s|^listen = .*|listen = $IP_NFS:9000|" $POOL
sed -i "s|^;*listen.allowed_clients.*|listen.allowed_clients = $IP_WEB1,$IP_WEB2|" $POOL
systemctl restart php$PHPV-fpm

# WP-CLI
if [ ! -f /usr/local/bin/wp ]; then
  curl -sSL -o /usr/local/bin/wp https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar
  chmod +x /usr/local/bin/wp
fi
WP="wp --path=/var/www/html --allow-root"
mkdir -p /var/www/html
cd /var/www/html

[ -f wp-settings.php ] || $WP core download
[ -f wp-config.php ] || $WP config create --dbname=$DB_NAME --dbuser=$DB_USER --dbpass=$DB_PASS --dbhost=$IP_PROXY

# Preparado para ir detrás de un balanceador
$WP config set WP_HOME "$WP_URL"
$WP config set WP_SITEURL "$WP_URL"
if ! grep -q HTTP_X_FORWARDED_PROTO wp-config.php; then
  cat > /tmp/snip.php <<'SNIP'
if (isset($_SERVER['HTTP_X_FORWARDED_PROTO']) && $_SERVER['HTTP_X_FORWARDED_PROTO'] === 'https') { $_SERVER['HTTPS'] = 'on'; }
SNIP
  sed -i '/^<?php/r /tmp/snip.php' wp-config.php
fi

# Instalación y personalización
$WP core is-installed || $WP core install --url="$WP_URL" --title="$WP_TITLE" \
  --admin_user="$WP_ADMIN" --admin_password="$WP_ADMIN_PASS" --admin_email="$WP_ADMIN_EMAIL" --skip-email
$WP theme is-installed astra || $WP theme install astra
$WP theme activate astra
if [ -z "$($WP post list --name=mi-primera-entrada --format=ids)" ]; then
  $WP post create --post_title="Mi primera entrada" --post_name=mi-primera-entrada \
    --post_content="Entrada propia de $WP_TITLE." --post_status=publish
fi
chown -R www-data:www-data /var/www/html

# Exportar solo a los dos servidores web, con root_squash
cat > /etc/exports <<CONF
/var/www/html $IP_WEB1(rw,sync,no_subtree_check,root_squash) $IP_WEB2(rw,sync,no_subtree_check,root_squash)
CONF
exportfs -ra
systemctl enable nfs-kernel-server
systemctl restart nfs-kernel-server
