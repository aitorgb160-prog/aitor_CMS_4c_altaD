#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive
ENVF=/vagrant/.env; [ -f "$ENVF" ] || ENVF=/vagrant/.env.example
set -a; source "$ENVF"; set +a
apt-get update -qq

# Balanceador Nginx
apt-get install -y nginx
rm -f /etc/nginx/sites-enabled/default
cat > /etc/nginx/conf.d/lb.conf <<CONF
upstream webs {
    server $IP_WEB1;
    server $IP_WEB2;
}
log_format lb '\$remote_addr [\$time_local] "\$request" \$status -> \$upstream_addr (\$upstream_http_x_servidor)';
server {
    listen 80 default_server;
    access_log /var/log/nginx/access.log lb;
    client_max_body_size 64m;
    location / {
        proxy_pass http://webs;
        proxy_connect_timeout 2s;
        proxy_set_header Host \$http_host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
}
CONF
nginx -t
systemctl enable nginx
systemctl restart nginx
