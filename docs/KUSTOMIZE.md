# Cómo se organiza el despliegue (Kustomize)

Este repositorio usa **Kustomize** (integrado en `kubectl`) para que la instalación de WebLogic sea:

- **base** reutilizable (recursos comunes)  
- **overlays** por versión / entorno (solo diferencias)

```
deploy/
├── base/                          # plantilla común (no “entorno”)
│   ├── kustomization.yaml
│   ├── namespace.yaml
│   ├── nfs-backend.yaml
│   ├── oracle.yaml
│   ├── domain-pv-pvc.yaml
│   ├── cluster.yaml
│   ├── domain.yaml
│   └── ingress-admin.yaml
└── overlays/
    ├── wls-14.1.2/                # WebLogic Server 14.1.2
    │   ├── kustomization.yaml
    │   ├── patches/               # FQDN, réplicas, …
    │   ├── secrets.yaml.example
    │   └── secrets/               # secrets.yaml real (gitignored)
    └── wls-14.1.2-example-staging # plantilla para clonar otro entorno
```

## Comandos

```bash
# Ver YAML final (sin aplicar)
kubectl kustomize deploy/overlays/wls-14.1.2

# Aplicar infra del overlay (secretos aparte)
kubectl apply -f deploy/overlays/wls-14.1.2/secrets/secrets.yaml
kubectl apply -k deploy/overlays/wls-14.1.2
```

O el script guiado:

```bash
export OVERLAY=wls-14.1.2
./scripts/install.sh
```

## Añadir otro entorno (mismo WebLogic 14.1.2)

```bash
cp -a deploy/overlays/wls-14.1.2 deploy/overlays/wls-14.1.2-demo
# edita patches/fqdn-and-frontend.yaml, replicas, secrets
kubectl apply -k deploy/overlays/wls-14.1.2-demo
```

## Añadir otra versión de instalación (p. ej. imagen/patch distinto)

1. Construye o documenta la imagen runtime + domain-creation nuevas.  
2. Crea `deploy/overlays/wls-14.1.2-psuXX/` (o el nombre de versión).  
3. Patch del Domain:

```yaml
apiVersion: weblogic.oracle/v9
kind: Domain
metadata:
  name: prd-nexia
spec:
  image: weblogic-14c:local-psuXX
  configuration:
    initializeDomainOnPV:
      domain:
        domainCreationImages:
          - image: wls14c-domain-creation:psuXX
```

4. Documenta el overlay en el README del repo.

## Qué no va en overlays públicos

- Contraseñas reales  
- Certificados / claves privadas  
- FQDN o IPs de producción (usa `middleware.host.com` o un host de demo)

## Apps en WebLogic (otro repositorio)

Las aplicaciones (WAR, Camel lab, fintech, etc.) **no** viven aquí.  
Este repo solo deja Admin + cluster listos. Un segundo repositorio puede:

- construir el WAR  
- desplegar con WLST / deployer / CI  
- opcionalmente usar Kustomize solo para Ingress de la app  

Eso mantiene la narrativa en LinkedIn clara:

1. **weblogic-kubernetes-deployments** → plataforma  
2. **repo de apps** → cargas útiles sobre el dominio  

## Por qué Kustomize y no copiar carpetas enteras

| Enfoque | Problema |
|---|---|
| Duplicar todo el YAML por versión | Drift, bugs corregidos solo en una copia |
| Kustomize base + patches | Una corrección en `base/` beneficia a todos los overlays |
| Helm charts propios | Más potente, más curva; WKO ya usa CRDs nativos |

Kustomize es ideal para enseñar en LinkedIn: se ve de un vistazo `base` vs `overlays/wls-14.1.2`.
