# Despliegue de WordPress en alta disponibilidad (LEMP en 4 capas)

## Índice

1. [Introducción](#1-introducción)
2. [Comienzo](#2-comienzo)
3. [Instalaciones y configuraciones](#3-instalaciones-y-configuraciones)
4. [Reinicio del clúster Galera](#4-reinicio-del-clúster-galera)
5. [Problemas encontrados](#5-problemas-encontrados)
6. [Bibliografía y uso de IA](#6-bibliografía-y-uso-de-ia)

## 1. Introducción

Se despliega WordPress sobre una pila LEMP en alta disponibilidad con cuatro capas, usando Vagrant (box `debian/bookworm64`). Todo se aprovisiona con scripts de BASH.

| Máquina | Capa | IP (red interna `red_interna`) |
|---|---|---|
| balanceador | 1 | 192.168.10.10 (puerto 8080 mapeado) |
| serverweb1 | 2 | 192.168.10.11 |
| serverweb2 | 2 | 192.168.10.12 |
| serverNFS | 2 | 192.168.10.13 |
| proxyBBDD | 3 | 192.168.10.20 |
| serverdatos | 4 | 192.168.10.31 |
| serverdatos2 | 4 | 192.168.10.32 |
| serverdatos3 | 4 | 192.168.10.33 |

Se necesitan unos 5,5 GB de RAM libres (512 MB por máquina y 1 GB por nodo del clúster).

## 2. Comienzo

Después del vagrant up, WordPress está disponible en http://localhost:8080.

Las máquinas se crean en este orden: nodos Galera, HAProxy, NFS, servidores web y balanceador, para que cada una encuentre lo que necesita.

![Estado de las máquinas](img/status.png)

## 3. Instalaciones y configuraciones

Cada script se puede ejecutar varias veces sin duplicar configuración.

- **scripts/db.sh**: instala MariaDB y Galera, configura el nodo (solo escucha en la red interna) y el nodo 1 arranca el clúster y crea la base de datos y los usuarios. El usuario de WordPress solo puede conectarse desde la IP de HAProxy.

![Estado del clúster](img/galera.png)

- **scripts/haproxy.sh**: reparte las conexiones por turnos (`roundrobin`) y comprueba el estado de cada nodo con `mysql-check`.

![Conexiones repartidas](img/haproxy.png)  

![Acceso denegado a un nodo](img/denegado.png)  

- **scripts/nfs.sh**: configura PHP-FPM por TCP (solo acepta a los dos servidores web), instala WordPress con WP-CLI (título, tema Astra y una entrada), prepara `wp-config.php` para el balanceador y exporta la carpeta por NFS con `root_squash`.

![PHP-FPM y exports](img/nfs.png)  

- **scripts/web.sh**: monta la carpeta por NFS (en `/etc/fstab`), configura Nginx, añade la cabecera `X-Servidor` y registra la IP del visitante.

![Montaje NFS y cabecera](img/web.png)  

- **scripts/balanceador.sh**: reparte entre los dos servidores web, deja de enviar peticiones al que cae y registra en `access.log` a qué servidor va cada petición.

![Log del balanceador](img/lb.png)  

![WordPress funcionando](img/wp.png)  

## 4. Reinicio del clúster Galera

Si se apagan todas las máquinas, el clúster hay que arrancarlo a mano:

1. En cada nodo, mirar `sudo cat /var/lib/mysql/grastate.dat`. Hay que arrancar primero el nodo con `safe_to_bootstrap: 1` el último que se apagó. Si ninguno lo tiene, elegir el de mayor `seqno` y poner `safe_to_bootstrap: 1`.
2. En ese nodo: `sudo galera_new_cluster`.
3. En los otros dos: `sudo systemctl start mariadb`.
4. Comprobar: `sudo mysql -e "show status like 'wsrep_cluster_size'"` debe mostrar 3.

## 5. Problemas encontrados

**Problema:** el navegador mostraba `ERR_TOO_MANY_REDIRECTS` al entrar en http://localhost:8080. El log del balanceador mostraba respuestas `301` generadas por WordPress (`X-Redirect-By: WordPress`).
 
**Solución:** se fijó el `Host` con el puerto al principio de `wp-config.php`. Lo hace el script `nfs.sh`.
 
```php
$_SERVER['HTTP_HOST'] = 'localhost:8080';
```

![error](img/error.png)  

## 6. Bibliografía y uso de IA

- WP-CLI: https://wp-cli.org/
- Material del módulo IAW
- Apoyo de Claude en errores y script
