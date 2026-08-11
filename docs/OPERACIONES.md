# Operaciones — WebLogic 14c en k3s

Runbook de laboratorio. Los nombres por defecto del dominio son de **ejemplo** (`prd-nexia` / `PRD_nexia`). Si los cambias, usa esta guía.

---

## 1. Estado del dominio

```bash
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml   # o KUBECONFIG de Rancher si aplica

kubectl -n weblogic-14c get pods,svc,domain,cluster,ingressroute

# Sustituye DOMAIN_UID si lo renombraste (por defecto: prd-nexia)
DOMAIN_UID=prd-nexia
kubectl -n weblogic-14c get domain "${DOMAIN_UID}" \
  -o jsonpath='{range .status.servers[*]}{.serverName}={.state}{"\n"}{end}'

kubectl -n weblogic-operator get pods
```

---

## 2. Cambiar el nombre del dominio (domainUID / domain home)

El dominio WebLogic y el recurso Kubernetes **no** es un solo campo. Si quieres un nombre distinto a `prd-nexia` / `PRD_nexia`, debes alinear **todos** estos sitios **antes** de la primera creación del dominio (`DomainAndRCU`).  
Si el dominio **ya existe**, renombrar es un proceso **destructivo en lab** (borras domain home / CR y vuelves a crear). No hay “rename in-place” simple.

### 2.1 Identificadores por defecto (lab)

| Concepto | Por defecto | Dónde se define |
|---|---|---|
| `domainUID` (K8s) | `prd-nexia` | `deploy/base/ y overlays: 60-domain-crd.yaml` → `metadata.name`, `spec.domainUID`, labels |
| Nombre del dominio WLS | `PRD_nexia` | `spec.domainHome` …`/domains/PRD_nexia` **y** modelo WDT `topology.Name` |
| Secretos (prefijo) | `prd-nexia-…` | `40-secrets.yaml.example` (nombres de Secret) |
| Cluster CR | `prd-nexia-wls-cluster` | `50-cluster-crd.yaml` + referencia en Domain CR |
| clusterName (WLS) | `wls_cluster` | `50-cluster-crd.yaml` + modelo WDT |
| Pods | `prd-nexia-adminserver`, `prd-nexia-wls-ms1`… | Generados por WKO con el `domainUID` |
| Prefijo RCU | `FIN14` | secret `…-rcu-access` |

### 2.2 Archivos a editar (checklist)

Sustituye de forma coherente, por ejemplo `prd-nexia` → `lab-wls` y `PRD_nexia` → `LAB_WLS`:

| Archivo | Qué cambiar |
|---|---|
| `docker/wdt-domain/models/prd-nexia.yaml` | `topology.Name` (nombre real del dominio WLS). Opcional: renombrar el archivo y actualizar build si aplica. **Reconstruir** imagen `wls14c-domain-creation:v1` si cambias el modelo. |
| `deploy/base/ y overlays: 60-domain-crd.yaml` | `metadata.name`, `weblogic.domainUID`, `spec.domainUID`, `domainHome`, `logHome`, nombres de secrets referenciados, `clusters[].name` |
| `deploy/base/ y overlays: 50-cluster-crd.yaml` | `metadata.name` (debe coincidir con lo referenciado en el Domain CR) y `clusterName` si también cambias el cluster en WDT |
| `deploy/base/ y overlays: 40-secrets.yaml.example` → tu `40-secrets.yaml` | Nombres de los tres Secrets; `webLogicCredentialsSecret` y RCU/OPSS deben coincidir con el Domain CR |
| `scripts/install.sh` | Labels `weblogic.domainUID=…` en el wait de pods (si lo hardcodeas) |
| `scripts/recreate-domain-pv.sh`, `fix-nodemanager-listen.sh` | Referencias a `prd-nexia` / `PRD_nexia` |
| Documentación / curls de operación | Usa variables `DOMAIN_UID` y `DOMAIN_NAME` |

### 2.3 Reglas que no puedes romper

1. `spec.domainUID` del Domain CR = prefijo de pods/services del operador.  
2. Nombre del Secret de credenciales WLS = el que pones en `webLogicCredentialsSecret`.  
3. Secret RCU: por convención lab `\<domainUID\>-rcu-access` y debe estar en `configuration.secrets`.  
4. `domainHome` debe terminar en el **mismo** nombre que `topology.Name` del modelo WDT.  
5. Si el domain home **ya** se creó en el PVC, cambiar el nombre **no** renombra carpetas: hay que borrar PVC/contenido de lab o usar un PVC nuevo.  
6. **No renombres en caliente** en un entorno con datos; en lab: apaga dominio → limpia PVC domain-shared → aplica de nuevo.

### 2.4 Ejemplo de variables (operación diaria)

```bash
export NS=weblogic-14c
export DOMAIN_UID=prd-nexia          # cámbialo si renombraste
export DOMAIN_NAME=PRD_nexia         # nombre en domain home / WDT
export ADMIN_POD=${DOMAIN_UID}-adminserver
export MS1_POD=${DOMAIN_UID}-wls-ms1

kubectl -n "$NS" get domain "$DOMAIN_UID"
kubectl -n "$NS" logs "$ADMIN_POD" -c weblogic-server --tail=50
```

---

## 3. Base de datos Oracle (puertos y orientación)

| Concepto | Valor lab | ¿Exponer a Internet? |
|---|---|---|
| Listener SQL\*Net | **1521/TCP** | **No.** Solo dentro del cluster |
| Service DNS interno | `oracle.weblogic-14c.svc.cluster.local` | Interno |
| Service (short) | `oracle.weblogic-14c.svc` o `oracle` (mismo ns) | Interno |
| PDB / service name | `FREEPDB1` | — |
| Connect string RCU (default) | `oracle.weblogic-14c.svc.cluster.local:1521/FREEPDB1` | Solo en el Secret RCU |
| Image | `gvenzl/oracle-free:23.9-full` | Pull, no NodePort |

### 3.1 Qué puede cambiar el usuario

| Campo | Archivo | Notas |
|---|---|---|
| `ORACLE_PASSWORD` / `APP_USER_PASSWORD` | `deploy/base/ y overlays: 20-oracle.yaml` | Deben coincidir con `rcu_admin_password` |
| Puerto del Service | `20-oracle.yaml` → `ports.port` | Si lo cambias a ≠ 1521, **actualiza** `rcu_db_conn_string` |
| Tamaño PVC `oracle-data` | `20-oracle.yaml` | Más espacio si recreas la BD |
| Service name / namespace | Manifests + DNS | Rompe RCU si no alineas connect string |

**No abras 1521 en el firewall del host** hacia el exterior. RCU y apps en el cluster llegan por la red de pods/Service. Exponer 1521 es una **vulnerabilidad grave**.

### 3.2 Comprobar listener (desde un pod del namespace)

```bash
kubectl -n weblogic-14c exec deploy/oracle -- bash -c \
  'echo "SELECT 1 FROM dual;" | sqlplus -s system/${ORACLE_PASSWORD}@//localhost:1521/FREEPDB1'
# O desde otro pod con cliente: oracle.weblogic-14c.svc:1521/FREEPDB1
```

---

## 4. Logs

```bash
DOMAIN_UID=prd-nexia
kubectl -n weblogic-14c logs ${DOMAIN_UID}-adminserver -c weblogic-server --tail=100
kubectl -n weblogic-14c logs ${DOMAIN_UID}-wls-ms1 -c weblogic-server --tail=100
kubectl -n weblogic-operator logs deploy/weblogic-operator --tail=50
```

---

## 5. Reinicios, escalado y por qué no usas Machines

### 5.1 Quién manda el ciclo de vida

El **WebLogic Kubernetes Operator** es la fuente de verdad:

- Crea pods Admin / managed según Domain + Cluster CR.
- Arranca **Node Manager solo dentro del pod** (típico `ListenAddress=127.0.0.1`, puerto `5556`) para lanzar `weblogic.Server` **en ese mismo contenedor**.
- **No** depende de un recurso **Machine** del dominio para “llegar” a un host y arrancar el server a distancia.

En dominio **on-prem**, Machine + NM en la red del host es el camino normal del botón Start de la consola. **Aquí no:** un Start desde Remote Console hacia `podIP:5556` suele fallar con *Connection refused*. Es diseño WKO, no un olvido de Machines.

| Acción | Cómo |
|---|---|
| Reiniciar un managed | `kubectl delete pod ${DOMAIN_UID}-wls-msN` |
| Reiniciar Admin | `kubectl delete pod ${DOMAIN_UID}-adminserver` |
| Escalar réplicas | Cluster CR `spec.replicas` → apply |
| Apagar dominio (lab) | Domain `serverStartPolicy: Never` o bajar réplicas a 0 |

```bash
DOMAIN_UID=prd-nexia
# Un MS
kubectl -n weblogic-14c delete pod ${DOMAIN_UID}-wls-ms1
# Ambos MS (operator puede arrancarlos en serie si maxConcurrentStartup=1)
kubectl -n weblogic-14c delete pod ${DOMAIN_UID}-wls-ms1 ${DOMAIN_UID}-wls-ms2
# Admin
kubectl -n weblogic-14c delete pod ${DOMAIN_UID}-adminserver

# Esperar estados
kubectl -n weblogic-14c get domain "$DOMAIN_UID" \
  -o jsonpath='{range .status.servers[*]}{.serverName}={.state} ready={.podReady}{"\n"}{end}'
```

Escalar managed servers: parche/overlay de réplicas del Cluster CR (`patches/cluster-replicas.yaml` o `spec.replicas`) → `kubectl apply -k …`.

### 5.2 Remote Console: Restart? y UNREACHABLE

- **Restart? = true** → hay cambio de config pendiente en ese server. Solución: reiniciar el **pod** correspondiente (sección 5.1), no “añadir Machine”.
- **State = UNREACHABLE** con pod `Running 1/1` → el Admin no ve el ServerRuntime (p. ej. Admin reiniciado hace horas y MS vivos desde hace días, o password/`boot.properties` desalineados). Suele bastar **recrear pods MS** (o todos) para re-sincronizar.
- No interpretes el fallo de Start/Shutdown por NM como “managed abajo” sin mirar `kubectl get pods` y el Domain status.

Validación con capturas: [README.md](../README.md#validación-con-weblogic-remote-console).

---

## 6. Cambiar FQDN (no es el domainUID)

El **FQDN** (`middleware.host.com` de ejemplo) es el nombre DNS público/lab. Es **independiente** del nombre del dominio WLS.

Archivos: `60-domain-crd.yaml` (FrontendHost), `70-ingress.yaml` (Host + headers), `30-domain-pv-pvc.yaml` (`nfs.server` en mononodo).

```bash
kubectl apply -f deploy/base/ y overlays: 60-domain-crd.yaml
kubectl apply -f deploy/base/ y overlays: 70-ingress.yaml
# Si cambias nfs.server del PV (inmutable):
./scripts/recreate-domain-pv.sh
```

TLS: [TLS-TRAEFIK.md](TLS-TRAEFIK.md).

**Dos capas de TLS:** certificado en **Traefik :7002** (navegador / Remote Console) ≠ keystores **Demo Identity/Trust** dentro de WebLogic (avisos 091032 del security report). Ver README (Security warnings).

---

## 7. Contraseñas

```bash
kubectl apply -f deploy/base/ y overlays: 40-secrets.yaml
# Oracle con datos ya inicializados: cambiar ORACLE_PASSWORD exige recrear PVC oracle-data (lab destructivo)
kubectl apply -f deploy/base/ y overlays: 20-oracle.yaml
kubectl -n weblogic-14c delete pod -l weblogic.domainUID=prd-nexia
```

**Nunca** subas `40-secrets.yaml` real a GitHub. **Cambia** todos los `ChangeMe_*` antes de publicar el host a Internet.

### 7.1 Rotar password de `weblogic` (cuidado)

No basta con editar el Secret y reiniciar a ciegas. En producción/lab se acopla:

1. Usuario en el realm (LDAP embebido del Admin).  
2. `boot.properties` cifrado en domain home (Admin y cada MS).  
3. Secret `…-weblogic-credentials` que usa el operator.  
4. A veces el **introspect ConfigMap** del operator reescribe boot identity.

Evíta caracteres que rompan `java.util.Properties` en `boot.properties` (p. ej. `#` sin cuidado). Tras rotar: alinea Secret + identity de arranque y **reinicia pods** Admin y managed. Si ves lockouts BEA-090078 / “User … locked”, hay clientes o health checks con la **password antigua**.

---

## 8. Troubleshooting

| Síntoma | Acción |
|---|---|
| Domain Failed / Creating largo | `describe domain`, logs introspector; RCU password = Oracle; imágenes en containerd |
| PVC no Bound | `nfs.server`, export host, `rpcinfo -p` |
| Console :7002 no abre | IngressRoute, entryPoint Traefik, DNS, **firewall host** ([FIREWALL.md](FIREWALL.md)) |
| Error RCU | `rcu_admin_password` vs `ORACLE_PASSWORD`; connect string host:puerto/servicio |
| Nombre de secreto incorrecto | Domain CR no encuentra credentials / RCU tras renombrar domainUID |
| Remote Console Start MS → *Connection refused* …`:5556` | **Esperado** sin Machine remota: usa `kubectl delete pod` (sección 5) |
| Servers UNREACHABLE en consola, pods Running | Reinicia MS (o todos); revisa password/`boot.properties` desalineados |
| Security warnings (091031–091033) | Hardening opcional; no = dominio caído (README) |
| umask 027 en keystores/`boot.properties` | Dirs del path ≤ `750`, ficheros sensibles `600`; Refresh Cache security report |
| Operator webhook CrashLoop | Dominio puede seguir operando; validar solo si aplicas Domain y falla el admission webhook |

```bash
DOMAIN_UID=prd-nexia
kubectl -n weblogic-14c describe domain "$DOMAIN_UID"
kubectl -n weblogic-14c get events --sort-by='.lastTimestamp' | tail -30
```

---

## 9. Backup domain home (lab)

```bash
DOMAIN_UID=prd-nexia
DOMAIN_NAME=PRD_nexia
kubectl -n weblogic-14c exec ${DOMAIN_UID}-adminserver -c weblogic-server -- \
  tar czf /tmp/domain-backup.tgz -C /u01/app/oracle/user_projects/domains "${DOMAIN_NAME}"
kubectl -n weblogic-14c cp \
  ${DOMAIN_UID}-adminserver:/tmp/domain-backup.tgz \
  ./domain-backup-$(date +%F).tgz -c weblogic-server
```

---

## 10. Higiene de seguridad (operación)

- Console solo por **HTTPS :7002** vía Traefik; no NodePort del AdminServer a Internet.  
- **No** publicar 1521 (Oracle) ni 2049 (NFS) al exterior.  
- Contraseñas distintas de las de la plantilla; rotar si el repo se copió en claro.  
- Preferir certificado con nombre de tu FQDN (no solo self-signed) si el host es público.  
- Firewall del host: solo puertos necesarios ([FIREWALL.md](FIREWALL.md)).  
- No expongas T3/8011 al exterior; apps vía Ingress propia o red interna.  
- Domain home en PVC: evita `775` en padres del path de security (umask 027 / production mode).
