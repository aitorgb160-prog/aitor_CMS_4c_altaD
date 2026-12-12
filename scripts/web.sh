#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive
ENVF=/vagrant/.env; [ -f "$ENVF" ] || ENVF=/vagrant/.env.example
set -a; source "$ENVF"; set +a
apt-get update -qq

# Servidor web el mismo script para los dos
apt-get install -y nginx nfs-common
mkdir -p /var/www/html
grep -q "$IP_NFS:/var/www/html" /etc/fstab || \
  echo "$IP_NFS:/var/www/html /var/www/html nfs defaults,_netdev,bg 0 0" >> /etc/fstab
mountpoint -q /var/www/html || mount /var/www/html

cat > /etc/nginx/sites-available/default <<CONF
server {
    listen 80 default_server;
    root /var/www/html;
    index index.php index.html;
    client_max_body_size 64m;

    # IP real del visitante (la manda el balanceador)
    set_real_ip_from $IP_BALANCEADOR;
    real_ip_header X-Forwarded-For;

    # Cabecera con el servidor que responde
    add_header X-Servidor \$hostname always;

    location / { try_files \$uri \$uri/ /index.php?\$args; }
    location ~ \.php\$ {
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_pass $IP_NFS:9000;
    }
}
CONF
nginx -t
systemctl enable nginx
systemctl restart nginx
