# WebLogic Kubernetes Deployments

Repositorio de **infraestructura**: desplegar **Oracle WebLogic Server** en Kubernetes (**k3s** / **Rancher**) con el **WebLogic Kubernetes Operator**, domain home en **NFS**, **Oracle** para RCU y **Traefik** para la consola.

| Este repo | Otro repo (recomendado) |
|---|---|
| Dominio WLS, cluster, secretos de infra, Ingress admin | Aplicaciones WAR, integraciones, pipelines |
| Versiones de **instalación** vía Kustomize overlays | Build y deploy de cada app al cluster |

Nombre del repositorio GitHub: **`weblogic-kubernetes-deployments`**

---

## Por qué esta estructura

```
deploy/base/                     ← plantilla común
deploy/overlays/wls-14.1.2/      ← WebLogic Server 14.1.2
deploy/overlays/<otra-versión>/  ← PSU, staging, 15c, etc. sin duplicar todo
```

- Vista clara: **base vs overlays por versión**.  
- Un cambio en `base/` se reutiliza en todos los overlays.  
- Las aplicaciones van en un **repositorio aparte**.

Detalle: [docs/KUSTOMIZE.md](docs/KUSTOMIZE.md).

---

## Alcance técnico

```
Internet
   │
   ▼
Traefik :7002 (TLS) ──► AdminServer :7001   /console  /em
                            │
                       domain home NFS (RWX)
                       └── wls_cluster (ms1, ms2 :8011)
                            │
                            └── oracle :1521 (solo cluster) → RCU FIN14_*
```

**No incluye:** Kafka, apps de negocio, ni NodePort de 1521/7001/8011.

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
| [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md) | Diagrama |
| [docs/REQUISITOS.md](docs/REQUISITOS.md) | Hardware |

---

## Seguridad (repo público)

- No subas `secrets/secrets.yaml`, `*.pem`, kubeconfig, IPs reales.  
- Plantillas `ChangeMe_*` y FQDN `middleware.host.com` son ejemplo.  
- No documentes “abrir Oracle 1521 a Internet”.

---

## Licencia

Scripts/YAML del lab: según tu política de publicación.  
**WebLogic / FMW / JDK Oracle**: licencia Oracle (no redistribuir binarios en Git).
