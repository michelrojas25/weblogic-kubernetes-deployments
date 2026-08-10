# Firewall del host — **nftables** (preferido)

Guía **genérica** para publicar solo la consola WebLogic vía Traefik (**7002/tcp**).  
Sin IPs, CIDR corporativos ni hostname reales del servidor.

## 1. ¿nftables o firewall-cmd?

| Herramienta | Cuándo usarla |
|---|---|
| **nftables** (`nft`) | Preferida si gestionas reglas a mano o el nodo ya usa **nft** como backend |
| firewalld (`firewall-cmd`) | Solo si tu distro/equipo ya opera **todo** el host vía firewalld |

En distribuciones modernas, **firewalld a menudo usa nftables por detrás**. Mezclar:

- reglas `nft` sueltas **y** `firewall-cmd`  
puede generar comportamiento confuso.

**Estrategia segura:** elige **una** vía de gestión del firewall del host.

- Este repositorio documenta **nftables** como método principal.  
- firewalld queda como apéndice opcional al final.

**No afecta a Kubernetes/WebLogic** elegir nft o firewalld: Traefik escucha igual. Solo cambia **cómo abres el puerto en el SO**.

## 2. Principio de puertos

| Puerto | ¿Abrir al exterior? | Motivo |
|---|---|---|
| **7002/tcp** | Solo si necesitas `/console` desde fuera del host | Traefik → AdminServer |
| 443/tcp | Opcional (apps futuras) | No requerido solo por este repo |
| **1521/tcp** | **No** | Oracle (RCU) solo en el cluster |
| **2049/tcp** | **No** | NFS domain home |
| **7001/tcp** | **No** | Admin en claro (interno) |
| **8011/tcp** | **No** | Managed servers internos |

## 3. nftables — ejemplo mínimo

No copies una política completa de producción. Añade **una regla** en **tu** chain de entrada existente, o el table de ejemplo del repo:

### 3.1 Fragmento de regla (conceptos)

```nft
# Aceptar solo la consola HTTPS de Traefik
# (inserta en tu chain input ya definida; nombres de table/chain son TUYOS)

# tcp dport 7002 ct state new,established accept
```

### 3.2 Table de ejemplo (plantilla del repositorio)

Archivo:

[`host/nftables/weblogic-console.nft`](../host/nftables/weblogic-console.nft)

```bash
sudo nft -c -f host/nftables/weblogic-console.nft
sudo nft -f host/nftables/weblogic-console.nft
```

Si ya tienes `inet filter input`, es preferible **añadir la regla ahí** en lugar de un segundo table.

### 3.3 Comprobar

```bash
sudo nft list ruleset | grep -E '7002|1521|2049' || true
```

### 3.4 Quitar el table de ejemplo

```bash
sudo nft delete table inet weblogic_console 2>/dev/null || true
```

## 4. Persistencia (sin datos del servidor)

Depende del SO:

- Debian/Ubuntu: a menudo `/etc/nftables.conf` + `systemctl enable nftables`  
- RHEL: `nftables` service / includes en `/etc/sysconfig/nftables.conf`  

Incluye **solo** el fragmento de 7002 en **tu** archivo de persistencia local (no subas la config completa del nodo a GitHub).

## 5. Qué no va a un repo público

- Source IPs / VPN corporativas  
- Nombres de interfaces reales del ISP  
- Políticas enteras del host de producción  

Los CIDR de administración van en runbooks **privados**.

## 6. Verificación funcional (placeholder)

```bash
curl -sk -o /dev/null -w '%{http_code}\n' https://TU_FQDN:7002/console
```

Si falla: IngressRoute + Traefik + DNS + **regla nft 7002**, en ese orden.

## 7. Apéndice: firewalld (solo si es tu estándar)

```bash
sudo firewall-cmd --permanent --add-port=7002/tcp
sudo firewall-cmd --reload
sudo firewall-cmd --list-ports
```

Si firewalld está activo, **no** cargues además `host/nftables/*.nft` a ciegas: unifica criterio.

## 8. Relación con este repo

- Traefik entryPoint **weblogic** = 7002 ([TLS-TRAEFIK.md](TLS-TRAEFIK.md)).  
- El cluster (k3s/Rancher) no sustituye el firewall del SO.  
- Oracle y NFS siguen internos aunque 7002 esté abierto.
