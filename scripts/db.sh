#!/bin/bash
set -e
export DEBIAN_FRONTEND=noninteractive
ENVF=/vagrant/.env; [ -f "$ENVF" ] || ENVF=/vagrant/.env.example
set -a; source "$ENVF"; set +a
apt-get update -qq

# Nodo Galera. Argumento $1 = número de nodo (1, 2 o 3). El nodo 1 arranca el clúster.
apt-get install -y mariadb-server galera-4 rsync
IPVAR="IP_DB$1"; MYIP="${!IPVAR}"

# Configuración
cat > /etc/mysql/mariadb.conf.d/99-galera.cnf <<CONF
[mysqld]
bind-address=$MYIP
binlog_format=ROW
default_storage_engine=InnoDB
innodb_autoinc_lock_mode=2
[galera]
wsrep_on=ON
wsrep_provider=/usr/lib/galera/libgalera_smm.so
wsrep_cluster_name=$GALERA_NAME
wsrep_cluster_address=gcomm://$IP_DB1,$IP_DB2,$IP_DB3
wsrep_node_address=$MYIP
wsrep_node_name=nodo$1
wsrep_sst_method=rsync
CONF

if [ "$1" = "1" ]; then
  # Solo se arranca un clúster nuevo si este nodo aún no está en uno
  if ! mysql -N -e "show status like 'wsrep_ready'" 2>/dev/null | grep -q ON; then
    systemctl stop mariadb
    galera_new_cluster
  fi
  # Base de datos y usuarios
  mysql <<SQL
CREATE DATABASE IF NOT EXISTS $DB_NAME;
CREATE USER IF NOT EXISTS '$DB_USER'@'$IP_PROXY' IDENTIFIED BY '$DB_PASS';
GRANT ALL ON $DB_NAME.* TO '$DB_USER'@'$IP_PROXY';
CREATE USER IF NOT EXISTS 'haproxy_check'@'$IP_PROXY';
FLUSH PRIVILEGES;
SQL
else
  systemctl restart mariadb
fi
