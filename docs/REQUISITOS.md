# Requisitos — WebLogic 14c en k3s

Solo para este repositorio: **WebLogic + NFS + Oracle + Traefik**.  
No hace falta Kafka ni imágenes de aplicaciones.

## Hardware

| Recurso | Mínimo lab |
|---|---|
| CPU | 4 vCPU |
| RAM | 16 GB |
| Disco | 80 GB libres |
| SO | Linux amd64 |

## Software

- **k3s** + kubectl (entorno validado también con **Rancher** como panel; ver [RANCHER-K3S.md](RANCHER-K3S.md))  
- Helm 3  
- nerdctl (socket containerd de k3s) + buildkit  
- git, curl, unzip  
- firewalld o nftables en el host (abrir solo lo necesario: [FIREWALL.md](FIREWALL.md))

## Binarios locales (no Git)

`docker/artifacts/`:

- `jdk-21_linux-x64.tar.gz`  
- `fmw_14.1.2.0.0_infrastructure.jar`  

## Imágenes a construir

| Imagen | Uso |
|---|---|
| `weblogic-14c:local` | AdminServer y managed servers |
| `wls14c-domain-creation:v1` | Job Domain + RCU |

## Imágenes públicas (pull)

| Imagen | Uso |
|---|---|
| `gvenzl/oracle-free:23.9-full` | BD RCU |
| Chart `weblogic-operator` 4.3.9 | Operador |
| Traefik (k3s) | Ingress :7002 |

## Checklist

- [ ] Nodo Ready  
- [ ] FQDN (reemplazo de `middleware.host.com`)  
- [ ] Contraseñas en `20-oracle.yaml` y `40-secrets.yaml` alineadas  
- [ ] Binarios en `artifacts/`  
- [ ] `./docker/build.sh`  
- [ ] `./scripts/00-install-operator.sh`  
- [ ] `./scripts/install.sh`  
- [ ] Consola `https://<FQDN>:7002/console`  

Ver guía principal: [../README.md](../README.md).
