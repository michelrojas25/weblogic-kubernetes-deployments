# WebLogic Kubernetes Deployments

Repositorio de **infraestructura**: desplegar **Oracle WebLogic Server** en Kubernetes (**k3s** / **Rancher**) con el **WebLogic Kubernetes Operator**, domain home en **NFS**, **Oracle** para RCU y **Traefik** para la consola.

| Este repo | Otros repos (serie) |
|---|---|
| Dominio WLS, cluster, secretos de infra, Ingress admin | Apps WAR / pipelines (`weblogic-apps`, etc.) |
| Versiones de **instalación** vía Kustomize overlays | IdP / SSO: **Keycloak + LDAP + SAML** (repo aparte, p. ej. `keycloak-saml`) |

Nombre del repositorio GitHub: **`weblogic-kubernetes-deployments`**

---

## Arquitectura

Diagrama consolidado del proyecto (Traefik, Operator, Admin/cluster, Oracle, NFS). FQDN de ejemplo: `middleware.host.com`.

![Arquitectura WebLogic en k3s](docs/diagrams/01-arquitectura-overview.png)

**Detalle completo** (namespaces, PVC, puertos, lifecycle Operator vs Machines, flujo de install y resto de diagramas PlantUML): [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md).

**No incluye este repo:** Kafka, apps de negocio, Keycloak/LDAP/SAML, ni NodePort de 1521/7001/8011.

---

## Por qué esta estructura

```
deploy/base/                     ← plantilla común
deploy/overlays/wls-14.1.2/      ← WebLogic Server 14.1.2
deploy/overlays/<otra-versión>/  ← PSU, staging, 15c, etc. sin duplicar todo
```

- Vista clara: **base vs overlays por versión**.  
- Un cambio en `base/` se reutiliza en todos los overlays.  
- Las aplicaciones y el IdP SAML van en **repositorios aparte**.

Detalle: [docs/KUSTOMIZE.md](docs/KUSTOMIZE.md).

---

## Por qué no hay Machines (todo lo mueve el Operator)

Diagrama lifecycle (on-prem vs WKO): [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md#ciclo-de-vida-operator-no-machines).

En un dominio **on-prem clásico** sueles tener:

| Pieza WebLogic | Rol |
|---|---|
| **Machine** | Host físico/VM asociado a un Node Manager |
| **Node Manager (NM)** | Escucha en la red del host (p. ej. `:5556`) y el **Admin** le manda *start/stop* de servers |
| **Remote Console / console** | Botones Start / Shutdown que llaman al NM vía esa Machine |

En **este diseño con WebLogic Kubernetes Operator (WKO)** eso **no aplica** como modelo operativo:

| On-prem | Con WKO (este repo) |
|---|---|
| Admin “conoce” Machines y NM remotos | **No se configura Machine** para gestionar el ciclo de vida de los pods |
| Start en consola → Admin → NM en la IP del host | **Operator** crea/elimina pods, arranca NM **local al pod** y el proceso `weblogic.Server` |
| Server = proceso en un host fijo | Server = **pod** (`{domainUID}-adminserver`, `{domainUID}-wls-ms1`, …) |
| Escala = más hosts + Machines | Escala = `replicas` del **Cluster** CR + Domain |

En la práctica del pod:

- Hay Node Manager **dentro** del contenedor, pero suele escuchar solo en **`127.0.0.1:5556`** (arranque local del server en ese pod).
- El Admin **no** puede conectar a `podIP:5556` → en Remote Console un **Start** de managed server termina en *Connection refused* al Node Manager. **Es esperado**, no un fallo de “falta Machine”.
- Quien decide *cuántos* managed y si deben existir es el recurso Kubernetes **Domain / Cluster**, no un árbol Machines del dominio.

**Qué sí hacer y qué no**

| Objetivo | Correcto | Incorrecto / engañoso |
|---|---|---|
| Arrancar o recuperar un MS | `kubectl delete pod …` (el operator lo recrea) o ajustar `replicas` / `serverStartPolicy` | Start/Shutdown en Remote Console contra NM |
| Ver estado runtime | Remote Console **Monitoring** + `kubectl get domain/pods` | Confiar solo en “Restart?” o en Start fallido |
| Configurar el dominio | Edit Tree / cambios + activate; reinicios vía **pods** | Asumir Machines + NM como en VM |

Resumen: **no “falta” configurar Machines**; el **operator sustituye** ese modelo. Remote Console: **monitorizar, configurar y security report**, no orquestar arranque en k8s.

Más detalle: [docs/OPERACIONES.md](docs/OPERACIONES.md).

---

## Estructura del repo

```
weblogic-kubernetes-deployments/
├── README.md
├── deploy/
│   ├── base/                         # recursos comunes
│   └── overlays/
│       ├── wls-14.1.2/               # WebLogic 14.1.2
│       └── wls-14.1.2-example-staging/  # plantilla de otro entorno
├── docker/                           # build weblogic-14c:local + WDT
├── docs/
│   ├── diagrams/                     # PlantUML (.puml) + PNG/SVG
│   └── images/                       # capturas validación (Remote Console)
├── host/nftables/                    # plantilla firewall (nft)
├── scripts/
└── traefik/                          # entryPoint :7002
```
---

## Qué cambiar vs qué puede quedar

### Debes cambiar

| Qué | Dónde |
|---|---|
| FQDN `middleware.host.com` | `deploy/overlays/wls-14.1.2/patches/*.yaml` |
| Contraseñas WebLogic / RCU / OPSS | `…/secrets/secrets.yaml` (desde `.example`) |
| Password Oracle + alinear RCU | `deploy/base/oracle.yaml` **y** `rcu_admin_password` |
| Firewall host | **nftables** — [docs/FIREWALL.md](docs/FIREWALL.md) (puerto **7002** si hace falta) |
| Binarios Oracle | `docker/artifacts/` (no Git) |

### Puede quedar por defecto

| Qué | Valor |
|---|---|
| Overlay | `wls-14.1.2` |
| Namespace | `weblogic-14c` |
| domainUID | `prd-nexia` (renombrar: [docs/OPERACIONES.md](docs/OPERACIONES.md)) |
| Puerto BD | **1521** solo interno |
| Réplicas | 2 managed (`patches/cluster-replicas.yaml`) |
| TLS | `tls: {}` (cert k3s) o cert propio ([docs/TLS-TRAEFIK.md](docs/TLS-TRAEFIK.md)) |

---

## Requisitos

- k3s (+ opcional **Rancher**): [docs/RANCHER-K3S.md](docs/RANCHER-K3S.md)  
- Helm 3, nerdctl, 16 GB RAM: [docs/REQUISITOS.md](docs/REQUISITOS.md)  
- Firewall del host con **nftables** (preferido): [docs/FIREWALL.md](docs/FIREWALL.md)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
kubectl get nodes
```

### nftables (ejemplo genérico)

```bash
sudo nft -c -f host/nftables/weblogic-console.nft
sudo nft -f host/nftables/weblogic-console.nft
```

No abras 1521 / 2049 / 7001 / 8011 al exterior.

---

## Instalación (overlay por defecto)

```bash
git clone https://github.com/michelrojas25/weblogic-kubernetes-deployments.git
cd weblogic-kubernetes-deployments

# 1) FQDN del overlay (varios patches)
export FQDN=TU_FQDN
grep -RIl 'middleware.host.com' deploy/overlays/wls-14.1.2/patches \
  | xargs -r sed -i "s/middleware.host.com/${FQDN}/g"

# 2) Secrets
cp deploy/overlays/wls-14.1.2/secrets.yaml.example \
   deploy/overlays/wls-14.1.2/secrets/secrets.yaml
# edita passwords (Oracle en base/oracle.yaml alineado con rcu_admin_password)

# 3) Binarios Oracle → docker/artifacts/  +  build
./docker/build.sh

# 4) Operador WKO
./scripts/00-install-operator.sh

# 5) Deploy
export OVERLAY=wls-14.1.2
./scripts/install.sh
```

Equivalente manual:

```bash
kubectl apply -f traefik/traefik-helmchartconfig.yaml
kubectl apply -f deploy/overlays/wls-14.1.2/secrets/secrets.yaml
kubectl apply -k deploy/overlays/wls-14.1.2
# (+ export NFS host: ./scripts/setup-host-nfs-export.sh y re-apply si hace falta)
```

Ver render final:

```bash
kubectl kustomize deploy/overlays/wls-14.1.2 | less
```

---

## Añadir otra “versión” de instalación

1. Copia `deploy/overlays/wls-14.1.2` → `deploy/overlays/<nombre>`.  
2. Parchea imagen / réplicas / FQDN.  
3. `kubectl apply -k deploy/overlays/<nombre>`.  

Ver [docs/KUSTOMIZE.md](docs/KUSTOMIZE.md).

---

## Repo de aplicaciones (recomendación)

Publica o mantén **aparte**, por ejemplo:

- `weblogic-apps` / `wls-lab-applications`  

Allí: WAR, CI, scripts de deploy al cluster `wls_cluster`.  
En LinkedIn la historia queda en dos capítulos limpios: **plataforma** → **apps**.

---

## Documentación

| Doc | Tema |
|---|---|
| [docs/KUSTOMIZE.md](docs/KUSTOMIZE.md) | Base / overlays / multi-versión |
| [docs/FIREWALL.md](docs/FIREWALL.md) | **nftables** (preferido) |
| [docs/TLS-TRAEFIK.md](docs/TLS-TRAEFIK.md) | Certificado SSL |
| [docs/OPERACIONES.md](docs/OPERACIONES.md) | Dominio, BD, backup |
| [docs/RANCHER-K3S.md](docs/RANCHER-K3S.md) | k3s + Rancher |
| [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md) | Arquitectura completa (todos los diagramas + tablas) |
| [docs/diagrams/](docs/diagrams/) | Fuentes PlantUML + PNG/SVG |
| [docs/REQUISITOS.md](docs/REQUISITOS.md) | Hardware |
| [docs/images/](docs/images/) | Capturas Remote Console (validación) |

---

## Validación con WebLogic Remote Console

Tras el install en **tu** cluster, comprueba el dominio con la **consola remota de Oracle**. Está pensada para quien clona este repo y despliega en su entorno: sustituye el FQDN de ejemplo por el tuyo y usa las credenciales de **tu** `secrets/secrets.yaml`.

Remote Console **observa y configura**; el **ciclo de vida de los pods** lo lleva el WebLogic Kubernetes Operator (ver [Por qué no hay Machines](#por-qué-no-hay-machines-todo-lo-mueve-el-operator)).

### Para qué sí / no

| Remote Console | Sí | No |
|---|---|---|
| Conexión al Admin por Traefik HTTPS | Monitorizar State/Health, cluster, security report | Orquestar arranque de MS como en VM |
| Monitoring Tree | Confirmar **RUNNING / ok** tras el install | “Arreglar” UNREACHABLE con botón **Start** |
| Edit Tree | Cambios de configuración de dominio | Sustituir `kubectl` / CR de Domain |
| Security Runtime | Ver hardening recomendado por Oracle | Interpretar warnings como “dominio caído” |
| Menú **Help** / User Tips | Ayuda in-app, tooltips `?`, docs y proyecto oficial | Sustituir runbooks de este repo |

### Descargar y ejecutar

```bash
# 1) Releases oficiales
# https://github.com/oracle/weblogic-remote-console/releases

# 2) Ejemplo de artefacto Linux (ajusta la versión si Oracle publica otra)
# weblogic-remote-console-3.0.5-linux.AppImage

# 3) Ejecutar
chmod +x weblogic-remote-console-3.0.5-linux.AppImage
./weblogic-remote-console-3.0.5-linux.AppImage
```

En Windows/macOS usa el instalador o binario de la misma página de [releases](https://github.com/oracle/weblogic-remote-console/releases).

### Help y User Tips (recomendado)

Dentro de la app puedes abrir la ayuda de Oracle en cualquier momento:

- Menú **Help** (barra superior), o  
- Icono de **bombilla / ayuda** en la barra de herramientas, o  
- **`?`** junto a un campo (tooltip) y **`?`** a nivel de página (detalle de atributos)

Ahí encuentran *User Tips* (productividad, personalización, conectividad, accessibility), el enlace al [proyecto GitHub de Remote Console](https://github.com/oracle/weblogic-remote-console), canal Slack `#remote-console` y la documentación oficial del producto.

![User Tips / Help de WebLogic Remote Console](docs/images/00-remote-console-user-tips-help.png)

Si un server no responde en el dashboard, la propia ayuda indica: **Monitoring Tree → Environment → Servers** → server → pestaña **Troubleshooting**.

### Configurar la conexión al Admin

En Remote Console → **Default Project** → crea un proveedor hacia **tu** Admin Server:

| Campo | Valor (ejemplo público de este repo) |
|---|---|
| **Name** | El nombre que quieras (p. ej. `WebLogic 14c Cloud`) |
| **URL** | `https://middleware.host.com:7002` → **cámbialo** por tu FQDN + entryPoint Traefik (`:7002`) |
| **User Name** | Usuario de tu secret `…-weblogic-credentials` (a menudo `weblogic`) |
| **Password** | Password de **tu** `deploy/overlays/…/secrets/secrets.yaml` (nunca lo subas a Git) |
| **Make Insecure Connection** | **Off** si confías en el TLS (CA pública o interna); **On** solo si usas el cert de k3s sin confiar en la CA en el cliente |
| **State** | Tras **Connect/Activate** debe pasar a **Connected** (en la captura de ejemplo puede verse *Inactive* antes de conectar) |

![Formulario de conexión al Admin (URL de ejemplo del repo)](docs/images/01-remote-console-conexion.png)

**TLS en dos capas:** el certificado que valida Remote Console en `:7002` es el de **Traefik** en tu cluster. Los avisos *Demo Identity / Demo Trust* del Domain Security Runtime hablan del **keystore interno de WebLogic**, no del cert del edge. Detalle: [docs/TLS-TRAEFIK.md](docs/TLS-TRAEFIK.md).

### Comprobar servers (Admin + managed)

**Monitoring Tree → Environment → Servers**

Esperado (nombres por defecto del overlay; si renombraste el domainUID, el prefijo de pods cambia):

| Server | State | Health |
|---|---|---|
| AdminServer | RUNNING | ok |
| wls-ms1 | RUNNING | ok |
| wls-ms2 | RUNNING | ok |

Columnas útiles:

- **Current Machine** — suele ir **vacía** en este diseño: no usas Machines on-prem; el lifecycle es del Operator.
- **State** — si es **UNREACHABLE**, el Admin no ve el runtime del MS. Mira primero el **pod** en Kubernetes.
- **Restart?** — `true` = cambio de config pendiente de reinicio **de ese server** (reinicia el pod; no es “falta Machine”).

![Servers RUNNING (Admin + managed)](docs/images/02-remote-console-servers.png)

Si Admin muestra `Restart? = true`, borra el **pod del Admin** para que WKO lo recree. **No** uses el botón **Start** de Remote Console para managed servers: el Node Manager del pod solo atiende en `127.0.0.1:5556`.

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml   # o tu kubeconfig
export NS=weblogic-14c
export DOMAIN_UID=prd-nexia   # el de tu Domain CR si lo cambiaste

# Managed servers
kubectl -n "$NS" delete pod ${DOMAIN_UID}-wls-ms1 ${DOMAIN_UID}-wls-ms2

# Admin (Restart? = true / cambios que lo exijan)
kubectl -n "$NS" delete pod ${DOMAIN_UID}-adminserver
```

Los managed pueden arrancar **en serie** si el Cluster CR tiene `maxConcurrentStartup: 1`.

![Servers: Restart? en Admin vs managed en RUNNING](docs/images/02b-remote-console-servers-restart-flag.png)

### Comprobar el cluster

**Monitoring Tree → Environment → Clustering → Cluster Runtime**

Esperado: managed en el cluster definido por tu modelo/overlay (**Health State = ok**, miembros visibles entre sí). El nombre del cluster en capturas de ejemplo puede variar; en la plantilla base suele alinearse con el Cluster CR / WDT.

![Cluster Runtime: managed healthy](docs/images/03-remote-console-cluster.png)

### Validación rápida con kubectl (recomendado junto a la consola)

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
export NS=weblogic-14c
export DOMAIN_UID=prd-nexia

kubectl -n "$NS" get pods -l weblogic.domainUID=${DOMAIN_UID} -o wide

kubectl -n "$NS" get domain "$DOMAIN_UID" \
  -o jsonpath='{range .status.servers[*]}{.serverName} {.state} ready={.podReady}{"\n"}{end}'

kubectl -n "$NS" get cluster
```

Dominio sano a nivel K8s: Domain **Available** / **Completed** y managed **RUNNING** con `podReady=True`.

---

### Security warnings: por qué pueden quedar (y no “rompen” el dominio)

En **Monitoring Tree → Environment → Domain Security Runtime** es normal el banner *“Security warnings detected”* con **production mode**. En el lab de este repo **no** bloquean que Admin / MS / cluster estén RUNNING.

![Domain Security Runtime: avisos de hardening](docs/images/04-remote-console-security-warnings.png)

Avisos típicos que se dejan como hardening **opcional** (no requisito del install):

| Id | Aviso | Por qué no es bloqueante del install |
|---|---|---|
| **091031** | Default internal servlets (tunneling T3/IIOP por HTTP/S) | Endurecimiento extra; el borde en k8s suele ser Traefik/firewall. Puedes poner `DefaultInternalServletsDisabled=true` y **reiniciar pods**. |
| **091032** | **Demo Identity / Demo Trust** | El HTTPS **público** es Traefik + **tu** cert. Los demos son keystore **interno** de WLS. CustomIdentity = paso de producción (cert + passphrases + reinicio), no del bootstrap del operator. |
| **091033** | Sin network channel solo-HTTPS | Oracle recomienda canal HTTPS dedicado; el tráfico externo útil pasa por Traefik `:7002` en este diseño. |

**Permisos umask 027 (si salen):** Oracle a menudo mira el **path padre**, no solo el fichero. dirs ≤ `750`, ficheros sensibles `600`, luego **Refresh Cache** en Domain Security Runtime (caché ~24 h).

**Regla:** dominio **operativo** = servers **RUNNING** + cluster **ok** + Domain Available en K8s. Security warnings = checklist de producción al endurecer tu entorno.

---

## Seguridad (repo público)

- No subas `secrets/secrets.yaml`, `*.pem`, kubeconfig, contraseñas ni FQDN reales de producción si no quieres exponerlos.  
- Plantillas: `ChangeMe_*` y FQDN de ejemplo **`middleware.host.com`**.  
- No abras Oracle **1521** a Internet.  
- Las capturas de este README usan nombres de ejemplo y la URL de conexión está con el FQDN de plantilla; en tu entorno usa **tu** host y secretos.  
- Si publicas capturas propias: sin passwords, sin IP internas, sin rutas `/u01/…` con datos sensibles, y URL con un host de ejemplo o enmascarado.

---

## Licencia

Scripts/YAML del lab: según tu política de publicación.  
**WebLogic / FMW / JDK Oracle**: licencia Oracle (no redistribuir binarios en Git).  
**WebLogic Remote Console**: producto/binarios de Oracle (descarga oficial, no empaquetados en este repo).
