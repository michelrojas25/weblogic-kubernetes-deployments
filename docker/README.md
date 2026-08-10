# Imágenes Docker — WebLogic 14.1.2 JRF

Solo imágenes del **dominio WebLogic** (sin apps).

| Archivo | Imagen |
|---|---|
| `Dockerfile` | `weblogic-14c:local` |
| `wdt-domain/Dockerfile` | `wls14c-domain-creation:v1` |
| `wdt-domain/models/prd-nexia.yaml` | Topología Admin + `wls_cluster` |
| `build.sh` | nerdctl → containerd de k3s |

## Binarios (no Git)

En `artifacts/`:

- `jdk-21_linux-x64.tar.gz`  
- `fmw_14.1.2.0.0_infrastructure.jar`  

## Build

```bash
./docker/build.sh

nerdctl --address /run/k3s/containerd/containerd.sock --namespace k8s.io images \
  | grep -E 'weblogic-14c|wls14c-domain-creation'
```

Licencia Oracle (OTN / comercial): no redistribuyas los instaladores.
