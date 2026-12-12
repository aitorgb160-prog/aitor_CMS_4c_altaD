#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive
ENVF=/vagrant/.env; [ -f "$ENVF" ] || ENVF=/vagrant/.env.example
set -a; source "$ENVF"; set +a
apt-get update -qq

# Balanceador de base de datos
apt-get install -y haproxy
cat > /etc/haproxy/haproxy.cfg <<CONF
global
    log /dev/log local0
    daemon
defaults
    mode tcp
    timeout connect 5s
    timeout client 1m
    timeout server 1m
listen mariadb
    bind $IP_PROXY:3306
    balance roundrobin
    option mysql-check user haproxy_check
    server db1 $IP_DB1:3306 check
    server db2 $IP_DB2:3306 check
    server db3 $IP_DB3:3306 check
CONF
systemctl enable haproxy
systemctl restart haproxy
